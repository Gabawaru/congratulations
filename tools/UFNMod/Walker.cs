using System;
using System.Collections.Generic;
using UnityEngine;

namespace UFNMod
{
    // First-person walk mode: a CharacterController spawned at the game camera, with its own
    // camera rendered on top. The game keeps running underneath. Settings: [FreeWalk] in UFN-mod.ini.
    public class Walker : MonoBehaviour
    {
        KeyCode _toggleKey = KeyCode.F8;
        float _walkSpeed = 2.5f, _runSpeed = 5f, _jumpSpeed = 4f, _gravity = 15f;
        float _sensitivity = 2f, _eyeHeight = 1.6f;
        bool _addColliders = true;
        KeyCode _flashlightKey = KeyCode.F;
        bool _flashlightOnStart = true;
        float _flashlightIntensity = 2.5f, _flashlightRange = 25f, _flashlightAngle = 60f;
        Light _flashlight;
        readonly List<Behaviour> _mutedEventSystems = new List<Behaviour>();

        bool _active;
        GameObject _body;
        CharacterController _controller;
        Camera _camera;
        float _pitch, _verticalSpeed;
        Vector3 _spawn;
        CursorLockMode _savedLock;
        bool _savedCursorVisible;
        int _collidersScene = -1;
        readonly List<MeshCollider> _addedColliders = new List<MeshCollider>();

        internal static void Ensure()
        {
            if (FindObjectOfType<Walker>() != null) return;
            var go = new GameObject("UFNMod.Walker");
            DontDestroyOnLoad(go);
            go.AddComponent<Walker>();
        }

        void Awake()
        {
            if (Enum.TryParse(Mod.Setting("FreeWalk", "key", "F8"), true, out KeyCode k)) _toggleKey = k;
            _walkSpeed = Mod.SettingFloat("FreeWalk", "walkSpeed", _walkSpeed);
            _runSpeed = Mod.SettingFloat("FreeWalk", "runSpeed", _runSpeed);
            _jumpSpeed = Mod.SettingFloat("FreeWalk", "jumpSpeed", _jumpSpeed);
            _sensitivity = Mod.SettingFloat("FreeWalk", "mouseSensitivity", _sensitivity);
            _eyeHeight = Mod.SettingFloat("FreeWalk", "eyeHeight", _eyeHeight);
            _addColliders = !string.Equals(Mod.Setting("FreeWalk", "addColliders", "true"), "false", StringComparison.OrdinalIgnoreCase);
            if (Enum.TryParse(Mod.Setting("FreeWalk", "flashlightKey", "F"), true, out KeyCode fk)) _flashlightKey = fk;
            _flashlightOnStart = !string.Equals(Mod.Setting("FreeWalk", "flashlight", "true"), "false", StringComparison.OrdinalIgnoreCase);
            _flashlightIntensity = Mod.SettingFloat("FreeWalk", "flashlightIntensity", _flashlightIntensity);
            _flashlightRange = Mod.SettingFloat("FreeWalk", "flashlightRange", _flashlightRange);
            _flashlightAngle = Mod.SettingFloat("FreeWalk", "flashlightAngle", _flashlightAngle);
            Mod.Log("FreeWalk ready, toggle key " + _toggleKey);
        }

        void Update()
        {
            if (_active && _body == null) Deactivate();
            if (Mod.MenuOpen) return;
            if (Input.GetKeyDown(_toggleKey))
            {
                try { if (_active) Deactivate(); else Activate(); }
                catch (Exception ex) { Mod.Log("FreeWalk ERROR " + ex); Deactivate(); }
            }
            if (_active && _body == null) Deactivate(); // scene changed under us
            if (_active && _flashlight != null && Input.GetKeyDown(_flashlightKey)) _flashlight.enabled = !_flashlight.enabled;
            if (_active) Move();
        }

        void Activate()
        {
            var source = FindGameCamera();
            if (source == null) { Mod.Log("FreeWalk: no active game camera"); return; }

            var newScene = EnsureColliders();
            SetAddedColliders(true);
            if (newScene || _safetyNet == null)
            {
                BuildSafetyNet();
                MapReport.Write(Mod.Root, source);
            }
            SetSafetyNet(true);

            // Feet on the floor below the game camera when there is one.
            // Feet on the floor below the game camera; with no floor within reach, stand at eye
            // height on a temporary invisible patch instead of dropping under the map.
            var eye = source.transform.position;
            Physics.SyncTransforms();
            Vector3 feet;
            if (Physics.Raycast(eye + Vector3.up * 0.1f, Vector3.down, out var hit, _eyeHeight + 1f, ~0, QueryTriggerInteraction.Ignore))
                feet = hit.point;
            else
            {
                feet = eye - Vector3.up * _eyeHeight;
                if (_safetyNet != null && _safetyNet.transform.Find("SpawnPatch") == null)
                {
                    AddBox("SpawnPatch", feet - Vector3.up * 0.5f, new Vector3(16f, 1f, 16f));
                    Mod.Log("FreeWalk: no floor under the camera, added a spawn patch at y=" + F(feet.y));
                }
            }
            _spawn = feet + Vector3.up * 0.05f;

            _body = new GameObject("UFNMod.WalkerBody");
            _body.transform.position = _spawn;
            _body.transform.rotation = Quaternion.Euler(0f, source.transform.eulerAngles.y, 0f);
            _controller = _body.AddComponent<CharacterController>();
            _controller.height = 1.75f;
            _controller.radius = 0.3f;
            _controller.center = new Vector3(0f, 0.875f, 0f);
            // The office lintel leaves less than 35 cm above the capsule during a step sweep.
            _controller.stepOffset = 0.15f;

            var camGo = new GameObject("UFNMod.WalkerCamera");
            camGo.transform.SetParent(_body.transform, false);
            camGo.transform.localPosition = new Vector3(0f, _eyeHeight, 0f);
            _camera = camGo.AddComponent<Camera>();
            _camera.CopyFrom(source);
            _camera.targetTexture = null;
            _camera.depth = source.depth + 50f;
            _camera.nearClipPlane = 0.05f;
            _pitch = NormalizeAngle(source.transform.eulerAngles.x);
            camGo.transform.localRotation = Quaternion.Euler(_pitch, 0f, 0f);

            _flashlight = camGo.AddComponent<Light>();
            _flashlight.type = LightType.Spot;
            _flashlight.intensity = _flashlightIntensity;
            _flashlight.range = _flashlightRange;
            _flashlight.spotAngle = _flashlightAngle;
            _flashlight.color = new Color(1f, 0.96f, 0.86f);
            _flashlight.shadows = LightShadows.Soft;
            _flashlight.renderMode = LightRenderMode.ForcePixel;
            _flashlight.enabled = _flashlightOnStart;

            // The game's UI reacts to hover (tablet, mask); the locked cursor sits mid-screen.
            _mutedEventSystems.Clear();
            foreach (var b in FindObjectsOfType<Behaviour>())
                if (b.enabled && b.GetType().Name == "EventSystem") { b.enabled = false; _mutedEventSystems.Add(b); }
            Mod.Walking = true;

            _verticalSpeed = 0f;
            _savedLock = Cursor.lockState;
            _savedCursorVisible = Cursor.visible;
            Cursor.lockState = CursorLockMode.Locked;
            Cursor.visible = false;
            _active = true;
            Mod.Log("FreeWalk on at " + _spawn + " (camera " + source.name + ")");
        }

        void Deactivate()
        {
            if (_body != null) Destroy(_body);
            _body = null; _controller = null; _camera = null; _flashlight = null;
            Mod.Walking = false;
            foreach (var b in _mutedEventSystems) if (b != null) b.enabled = true;
            _mutedEventSystems.Clear();
            SetAddedColliders(false);
            SetSafetyNet(false);
            if (_active)
            {
                Cursor.lockState = _savedLock;
                Cursor.visible = _savedCursorVisible;
                Mod.Log("FreeWalk off");
            }
            _active = false;
        }

        void Move()
        {
            _body.transform.Rotate(0f, Input.GetAxis("Mouse X") * _sensitivity, 0f);
            _pitch = Mathf.Clamp(_pitch - Input.GetAxis("Mouse Y") * _sensitivity, -85f, 85f);
            _camera.transform.localRotation = Quaternion.Euler(_pitch, 0f, 0f);

            // Both QWERTY and AZERTY layouts, plus arrows.
            float forward = Axis(KeyCode.W, KeyCode.Z, KeyCode.UpArrow) - Axis(KeyCode.S, KeyCode.S, KeyCode.DownArrow);
            float right = Axis(KeyCode.D, KeyCode.D, KeyCode.RightArrow) - Axis(KeyCode.A, KeyCode.Q, KeyCode.LeftArrow);
            var speed = Input.GetKey(KeyCode.LeftShift) ? _runSpeed : _walkSpeed;
            var move = (_body.transform.forward * forward + _body.transform.right * right);
            if (move.sqrMagnitude > 1f) move.Normalize();
            move *= speed;

            if (_controller.isGrounded)
            {
                _verticalSpeed = -1f;
                if (Input.GetKeyDown(KeyCode.Space)) _verticalSpeed = _jumpSpeed;
            }
            else _verticalSpeed -= _gravity * Time.unscaledDeltaTime;
            move.y = _verticalSpeed;

            _controller.Move(move * Time.unscaledDeltaTime);

            if (_body.transform.position.y < _spawn.y - 30f)
            {
                Mod.Log("FreeWalk: fell out of the map, respawning");
                _controller.enabled = false;
                _body.transform.position = _spawn;
                _controller.enabled = true;
                _verticalSpeed = 0f;
            }
        }

        // Many scenes only have colliders on clickable props; give static geometry colliders
        // while walking, and switch them off again so the game's click raycasts are unaffected.
        bool EnsureColliders()
        {
            var scene = UnityEngine.SceneManagement.SceneManager.GetActiveScene().handle;
            if (_collidersScene == scene) return false;
            _collidersScene = scene;
            if (!_addColliders) return true;
            _addedColliders.RemoveAll(c => c == null);
            var world = WorldCollision.Create(Mod.Root);
            if (world != null) _addedColliders.Add(world);
            int added = 0, skipped = 0;
            foreach (var filter in FindObjectsOfType<MeshFilter>())
            {
                var mesh = filter.sharedMesh;
                if (mesh == null || filter.GetComponent<Collider>() != null || filter.GetComponent<MeshRenderer>() == null) continue;
                // Unity cannot cook a collider from a non-readable mesh; WorldCollision covers the level.
                if (!mesh.isReadable) { skipped++; continue; }
                try
                {
                    var c = filter.gameObject.AddComponent<MeshCollider>();
                    c.sharedMesh = mesh;
                    c.enabled = false;
                    _addedColliders.Add(c);
                    added++;
                }
                catch { skipped++; }
            }
            Mod.Log("FreeWalk: added " + added + " mesh colliders (" + skipped + " non-readable skipped)" + (world != null ? " + level collision" : ""));
            return true;
        }

        void SetAddedColliders(bool on)
        {
            foreach (var c in _addedColliders) if (c != null) c.enabled = on;
            if (on) MuteGameColliders(); else RestoreGameColliders();
        }

        // The game's own colliders exist for clicking, not walking: the tablet and mask ride on
        // the game camera (right where the walker spawns) and desk clutter snags the capsule.
        readonly List<Collider> _mutedColliders = new List<Collider>();

        void MuteGameColliders()
        {
            _mutedColliders.Clear();
            foreach (var c in FindObjectsOfType<Collider>())
            {
                if (!c.enabled || c.isTrigger || c.name.StartsWith("UFNMod.") || c is CharacterController) continue;
                if (c.transform.parent != null && c.transform.parent.name == "UFNMod.SafetyNet") continue;
                var size = c.bounds.size;
                bool onCamera = c.GetComponentInParent<Camera>() != null;
                bool clutter = Mathf.Max(size.x, Mathf.Max(size.y, size.z)) < 0.6f;
                if (!onCamera && !clutter) continue;
                c.enabled = false;
                _mutedColliders.Add(c);
            }
            Mod.Log("FreeWalk: muted " + _mutedColliders.Count + " game colliders (camera props and clutter)");
        }

        void RestoreGameColliders()
        {
            foreach (var c in _mutedColliders) if (c != null) c.enabled = true;
            _mutedColliders.Clear();
        }

        // Invisible floor and walls around the whole level, so missing geometry never drops
        // the player into the void. Real replacement pieces are built from UFN-map.txt.
        GameObject _safetyNet;

        void BuildSafetyNet()
        {
            if (_safetyNet != null) Destroy(_safetyNet);
            if (!MapReport.TryLevelBounds(out var b)) return;
            Physics.SyncTransforms();
            b.Expand(new Vector3(4f, 0f, 4f));
            _safetyNet = new GameObject("UFNMod.SafetyNet");
            const float t = 1f;
            // Under the whole level, so it only catches what falls through real geometry.
            var floorY = b.min.y - 1f;
            AddBox("Floor", new Vector3(b.center.x, floorY - t / 2f, b.center.z), new Vector3(b.size.x, t, b.size.z));
            var h = b.max.y - floorY + 2f;
            var cy = floorY + h / 2f;
            AddBox("WallN", new Vector3(b.center.x, cy, b.max.z + t / 2f), new Vector3(b.size.x + 2 * t, h, t));
            AddBox("WallS", new Vector3(b.center.x, cy, b.min.z - t / 2f), new Vector3(b.size.x + 2 * t, h, t));
            AddBox("WallE", new Vector3(b.max.x + t / 2f, cy, b.center.z), new Vector3(t, h, b.size.z));
            AddBox("WallW", new Vector3(b.min.x - t / 2f, cy, b.center.z), new Vector3(t, h, b.size.z));
            _safetyNet.SetActive(false);
            Mod.Log("FreeWalk: safety net around " + b + " floor y=" + F(floorY));
        }

        void AddBox(string name, Vector3 center, Vector3 size)
        {
            var go = new GameObject(name);
            go.transform.SetParent(_safetyNet.transform, false);
            go.transform.position = center;
            go.AddComponent<BoxCollider>().size = size;
        }

        void OnDestroy() => Deactivate();

        void SetSafetyNet(bool on)
        {
            if (_safetyNet != null) _safetyNet.SetActive(on);
        }

        static Camera FindGameCamera()
        {
            var main = Camera.main;
            if (main != null && main.isActiveAndEnabled) return main;
            Camera best = null;
            foreach (var c in Camera.allCameras)
                if (c.targetTexture == null && (best == null || c.depth > best.depth)) best = c;
            return best;
        }

        static float Axis(KeyCode a, KeyCode b, KeyCode c) => Input.GetKey(a) || Input.GetKey(b) || Input.GetKey(c) ? 1f : 0f;
        static float NormalizeAngle(float a) => a > 180f ? a - 360f : a;
        static string F(float f) => f.ToString("0.##", System.Globalization.CultureInfo.InvariantCulture);
    }
}
