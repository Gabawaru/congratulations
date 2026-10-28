using System;
using System.Collections.Generic;
using System.IO;
using System.Reflection;
using UnityEngine;
using UnityEngine.SceneManagement;

namespace UFNMod
{
    public sealed class Patron : MonoBehaviour
    {
        internal PatronState State;
        readonly Dictionary<string, Employee> _staff = new Dictionary<string, Employee>();
        readonly List<Behaviour> _mutedEvents = new List<Behaviour>();
        int _scene = -1;
        bool _managed, _saveBlocked;
        string _message = "";
        CursorLockMode _cursorLock;
        bool _cursorVisible;
        bool _menuWhileWalking;
        Vector2 _scroll;
        string SavePath => Path.Combine(Mod.Root, "UFN-patron.save");
        bool InRestaurant => SceneManager.GetActiveScene().name == "Map";

        internal static void Ensure()
        {
            if (FindObjectOfType<Patron>() != null) return;
            var go = new GameObject("UFNMod.Patron");
            DontDestroyOnLoad(go);
            go.AddComponent<Patron>();
        }

        void Awake()
        {
            try { State = PatronState.Load(SavePath); }
            catch (Exception ex)
            {
                State = new PatronState { Enabled = false };
                _saveBlocked = true;
                _message = "Sauvegarde illisible, conservee : " + ex.Message;
                Mod.Log("Patron save ERROR " + ex);
            }
            Mod.Log("Patron ready: F7, save " + SavePath);
            if (Array.IndexOf(Environment.GetCommandLineArgs(), "-patron-smoke") >= 0)
                gameObject.AddComponent<PatronSmoke>();
        }

        System.Collections.IEnumerator Start()
        {
            if (Array.IndexOf(Environment.GetCommandLineArgs(), "-patron-start") < 0) yield break;
            yield return null;
            State.Enabled = true;
            SceneManager.LoadScene("Map");
        }

        void Update()
        {
            int scene = SceneManager.GetActiveScene().handle;
            if (scene != _scene)
            {
                SetMenu(false);
                StopManaging();
                _staff.Clear();
                _scene = scene;
                if (InRestaurant) SetMenu(true);
            }
            if (Input.GetKeyDown(KeyCode.F7) || (Mod.MenuOpen && Input.GetKeyDown(KeyCode.Escape))) SetMenu(!Mod.MenuOpen);
            if (!InRestaurant) return;
            if (State.Enabled && !_managed) StartManaging();
            else if (!State.Enabled && _managed) StopManaging();
        }

        internal void SetMenu(bool open)
        {
            if (Mod.MenuOpen == open) return;
            if (open)
            {
                _cursorLock = Cursor.lockState;
                _cursorVisible = Cursor.visible;
                _menuWhileWalking = Mod.Walking;
                foreach (var b in FindObjectsOfType<Behaviour>())
                    if (b.enabled && b.GetType().Name == "EventSystem") { b.enabled = false; _mutedEvents.Add(b); }
                Cursor.lockState = CursorLockMode.None;
                Cursor.visible = true;
            }
            else
            {
                foreach (var b in _mutedEvents) if (b != null) b.enabled = true;
                _mutedEvents.Clear();
                Cursor.lockState = _menuWhileWalking && !Mod.Walking ? CursorLockMode.None : _cursorLock;
                Cursor.visible = _menuWhileWalking && !Mod.Walking || _cursorVisible;
            }
            Mod.MenuOpen = open;
        }

        internal void StartManaging()
        {
            _staff.Clear();
            foreach (var b in Resources.FindObjectsOfTypeAll<MonoBehaviour>())
            {
                if (!b.gameObject.scene.IsValid() || b.gameObject.scene.handle != _scene) continue;
                string name = null, field = null;
                switch (b.GetType().Name)
                {
                    case "Bonnie": name = "Bonfie"; field = "coveVisual"; break;
                    case "Chica": name = "Chiku"; field = "kitchenVisual"; break;
                    case "Foxy": name = "Fexa"; field = "coveStage0Visual"; break;
                    case "FreddyFazbear": name = "Frenni"; field = "stageVisual"; break;
                    case "GoldenFreddy": name = "Type 0"; field = "goldenFreddyModel"; break;
                    case "MusicBox": name = "Marie"; field = "puppetObject"; break;
                }
                if (name == null || _staff.ContainsKey(name)) continue;
                var model = b.GetType().GetField(field)?.GetValue(b) as GameObject;
                if (model == null) { Mod.Log("Patron unavailable: " + name + " (" + field + ")"); continue; }
                var employee = new Employee(model);
                foreach (var f in b.GetType().GetFields(BindingFlags.Public | BindingFlags.Instance))
                    if (f.FieldType == typeof(GameObject) && (f.Name.EndsWith("Visual") || f.Name == field))
                        employee.Capture(f.GetValue(b) as GameObject);
                _staff.Add(name, employee);
                Mod.Log("Patron employee " + name + ": " + model.name + " feet " + employee.Feet);
            }
            Mod.PatronActive = true;
            _managed = true;
            DefaultStation("Accueil", new Vector3(-6f, -1f, -1f));
            DefaultStation("Salle", FeetOf("Frenni", new Vector3(-14f, -1f, -5f)));
            DefaultStation("Cuisine", FeetOf("Chiku", new Vector3(-10f, -1f, 7f)));
            DefaultStation("Pause", FeetOf("Bonfie", new Vector3(-15f, -1f, -10f)));
            ApplyAssignments();
        }

        Vector3 FeetOf(string name, Vector3 fallback) => _staff.TryGetValue(name, out var e) ? e.Feet : fallback;
        void DefaultStation(string job, Vector3 position)
        {
            if (!State.Stations.ContainsKey(job)) State.Stations[job] = new[] { position.x, position.y, position.z };
        }

        internal void StopManaging()
        {
            foreach (var employee in _staff.Values) employee.Restore();
            _staff.Clear();
            Mod.PatronActive = false;
            _managed = false;
        }

        internal void ApplyAssignments()
        {
            if (!_managed) return;
            var slots = new Dictionary<string, int>();
            foreach (var name in PatronState.Staff)
            {
                if (!_staff.TryGetValue(name, out var employee)) continue;
                string job = State.Open ? State.Roles[name] : "Pause";
                var p = State.Stations[job];
                slots.TryGetValue(job, out int slot);
                slots[job] = slot + 1;
                // shortcut: instant placement at stations; add navigation when continuous travel is needed.
                employee.Place(new Vector3(p[0] + slot % 3 * 1.5f, p[1], p[2] + slot / 3 * 1.5f));
            }
        }

        internal void Save()
        {
            if (_saveBlocked) { _message = "Sauvegarde bloquee : renommer UFN-patron.save pour repartir sans perdre le fichier."; return; }
            try { State.Save(SavePath); _message = "Affectations sauvegardees."; }
            catch (Exception ex) { _message = "Echec sauvegarde : " + ex.Message; Mod.Log("Patron save ERROR " + ex); }
        }

        void OnGUI()
        {
            if (!Mod.MenuOpen)
            {
                if (InRestaurant) GUI.Box(new Rect(12, 12, 370, 30), "F7 Patron | F8 Marche | " + (State.Enabled ? (State.Open ? "Restaurant ouvert" : "Restaurant ferme") : "Jeu normal"));
                return;
            }
            float scale = Mathf.Min(Screen.width / 1000f, Screen.height / 720f);
            var matrix = GUI.matrix;
            GUI.matrix = Matrix4x4.TRS(Vector3.zero, Quaternion.identity, new Vector3(scale, scale, 1));
            var area = new Rect((Screen.width / scale - 940) / 2, 15, 940, 690);
            GUILayout.BeginArea(area, GUI.skin.window);
            GUILayout.Label("PATRON DU RESTAURANT", GUI.skin.box);
            GUILayout.Label("F7 / Echap : fermer le menu   |   F8 : marcher   |   Les ordres placent immediatement l'equipe aux postes.");
            if (!InRestaurant)
            {
                GUILayout.Label("Lance une partie pour retrouver l'equipe dans le restaurant.");
                if (GUILayout.Button("Entrer dans le restaurant en mode Patron", GUILayout.Height(42)))
                {
                    State.Enabled = true; Save(); SetMenu(false); SceneManager.LoadScene("Map");
                }
            }
            else
            {
                bool enabled = GUILayout.Toggle(State.Enabled, "Activer le mode Patron (desactiver pour retrouver le jeu normal)");
                if (enabled != State.Enabled)
                {
                    State.Enabled = enabled;
                    if (enabled) StartManaging(); else StopManaging();
                    Save();
                }
                GUI.enabled = State.Enabled;
                if (GUILayout.Button(State.Open ? "Fermer le restaurant - envoyer l'equipe en pause" : "Ouvrir le restaurant - appliquer les affectations", GUILayout.Height(36)))
                { State.Open = !State.Open; ApplyAssignments(); Save(); }
                _scroll = GUILayout.BeginScrollView(_scroll, GUILayout.Height(370));
                foreach (var name in PatronState.Staff)
                {
                    GUILayout.BeginHorizontal(GUI.skin.box);
                    bool available = _staff.ContainsKey(name);
                    GUILayout.Label(name + "\n" + (!available ? "Absent de cette scene" : (!State.Open ? "En pause (ferme)" : State.Roles[name])), GUILayout.Width(180));
                    int current = Array.IndexOf(PatronState.Jobs, State.Roles[name]);
                    GUI.enabled = State.Enabled && available;
                    int selected = GUILayout.SelectionGrid(current, PatronState.Jobs, 4, GUILayout.Height(42));
                    if (selected != current) { State.Roles[name] = PatronState.Jobs[selected]; ApplyAssignments(); Save(); }
                    GUILayout.EndHorizontal();
                }
                GUILayout.EndScrollView();
                GUI.enabled = State.Enabled;
                GUILayout.Label("Emplacement des postes : marche a l'endroit voulu, ouvre F7 puis clique le poste.");
                GUILayout.BeginHorizontal();
                var body = GameObject.Find("UFNMod.WalkerBody");
                GUI.enabled = State.Enabled && body != null;
                foreach (var job in PatronState.Jobs)
                    if (GUILayout.Button(job + " ici", GUILayout.Height(32)))
                    {
                        var p = body.transform.position;
                        State.Stations[job] = new[] { p.x, p.y, p.z };
                        ApplyAssignments(); Save();
                    }
                GUILayout.EndHorizontal();
                GUI.enabled = true;
                if (body == null) GUILayout.Label("Active la marche avec F8 pour placer les postes.");
            }
            GUI.enabled = true;
            GUILayout.Label(_message);
            if (GUILayout.Button("Reprendre le jeu", GUILayout.Height(32))) SetMenu(false);
            GUILayout.EndArea();
            GUI.matrix = matrix;
        }

        void OnDestroy() { SetMenu(false); StopManaging(); }

        sealed class Employee
        {
            readonly GameObject _model;
            readonly List<Visual> _visuals = new List<Visual>();
            readonly Vector3 _pivotOffset;
            internal readonly Vector3 Feet;
            internal Employee(GameObject model)
            {
                _model = model;
                var renderers = model.GetComponentsInChildren<Renderer>(true);
                var bounds = new Bounds(model.transform.position, Vector3.zero);
                if (renderers.Length > 0)
                {
                    bounds = renderers[0].bounds;
                    foreach (var renderer in renderers) bounds.Encapsulate(renderer.bounds);
                }
                Feet = new Vector3(bounds.center.x, bounds.min.y, bounds.center.z);
                _pivotOffset = model.transform.position - Feet;
            }
            internal void Capture(GameObject go)
            {
                if (go == null || _visuals.Exists(v => v.Object == go)) return;
                _visuals.Add(new Visual { Object = go, Position = go.transform.position, Rotation = go.transform.rotation, Active = go.activeSelf });
            }
            internal void Place(Vector3 feet)
            {
                foreach (var v in _visuals) if (v.Object != null && v.Object != _model) v.Object.SetActive(false);
                if (_model == null) return;
                _model.transform.position = feet + _pivotOffset;
                _model.SetActive(true);
            }
            internal void Restore()
            {
                foreach (var v in _visuals)
                    if (v.Object != null)
                    {
                        v.Object.transform.SetPositionAndRotation(v.Position, v.Rotation);
                        v.Object.SetActive(v.Active);
                    }
            }
            sealed class Visual { internal GameObject Object; internal Vector3 Position; internal Quaternion Rotation; internal bool Active; }
        }
    }
}
