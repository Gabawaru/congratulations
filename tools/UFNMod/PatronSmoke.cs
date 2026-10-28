using System;
using System.Collections;
using System.IO;
using System.Reflection;
using UnityEngine;
using UnityEngine.SceneManagement;

namespace UFNMod
{
    // Runs only when explicitly launched with -patron-smoke; never writes the player's save.
    public sealed class PatronSmoke : MonoBehaviour
    {
        IEnumerator Start()
        {
            var patron = GetComponent<Patron>();
            patron.State = new PatronState { Enabled = false };
            SceneManager.LoadScene("Map");
            for (int i = 0; i < 30; i++) yield return null;
            try
            {
                Check(SceneManager.GetActiveScene().name == "Map", "restaurant scene loaded");
                var chica = FindController("Chica");
                var model = (GameObject)chica.GetType().GetField("kitchenVisual").GetValue(chica);
                var originalPosition = model.transform.position;
                bool originalActive = model.activeSelf;
                var fox = FindController("Foxy");
                var sequence = (IEnumerator)fox.GetType().GetMethod("EnterOfficeAfterRun", BindingFlags.Instance | BindingFlags.NonPublic).Invoke(fox, null);
                Check(sequence.MoveNext(), "existing survival sequence started");
                var sequenceState = sequence.GetType().GetField("<>1__state", BindingFlags.Instance | BindingFlags.NonPublic);
                int waitingState = (int)sequenceState.GetValue(sequence);
                patron.State.Enabled = true;
                patron.StartManaging();
                Check(Mod.PatronActive, "survival paused");
                Check(patron.State.Stations.Count == 4, "four stations ready");
                bool heldSequence = sequence.MoveNext() && (int)sequenceState.GetValue(sequence) == waitingState;
                var power = FindController("PowerModeManager");
                var hud = FindController("HUDController");
                var mode = power.GetType().GetField("currentMode");
                var previousMode = mode.GetValue(power);
                mode.SetValue(power, Enum.Parse(mode.FieldType, "PowerGenerator"));
                var noise = hud.GetType().GetField("noise", BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic);
                float previousNoise = (float)noise.GetValue(hud);
                power.GetType().GetMethod("Update", BindingFlags.Instance | BindingFlags.NonPublic).Invoke(power, null);
                bool heldPower = (float)noise.GetValue(hud) == previousNoise;
                mode.SetValue(power, previousMode);
                Mod.Log("Patron regression: sequence held=" + heldSequence + ", power held=" + heldPower);
                Check(heldSequence && heldPower, "active sequences and power modes suspended");
                patron.State.Open = true;
                patron.State.Roles["Chiku"] = "Cuisine";
                patron.State.Stations["Cuisine"] = new[] { -10f, -1f, 6f };
                patron.ApplyAssignments();
                Check(model.activeInHierarchy, "employee model visible");
                Check(model.transform.position != originalPosition, "assignment moves employee");
                var workPosition = model.transform.position;
                patron.State.Open = false;
                patron.ApplyAssignments();
                Check(model.transform.position != workPosition, "closing sends employee to break");
                Check(patron.State.Roles["Chiku"] == "Cuisine", "closing preserves assignment");
                patron.SetMenu(false);
                patron.SetMenu(true);
                Check(Mod.BlockInput && Cursor.visible && Cursor.lockState == CursorLockMode.None, "menu owns input and cursor");
                patron.SetMenu(false);
                Check(!Mod.BlockInput, "menu releases input");
                patron.State.Enabled = false;
                patron.StopManaging();
                Check(!Mod.PatronActive && model.transform.position == originalPosition && model.activeSelf == originalActive, "original game restored");
                Check(!sequence.MoveNext(), "survival sequence resumes after Patron");
                var walker = FindObjectOfType<Walker>();
                walker.GetType().GetMethod("Activate", BindingFlags.Instance | BindingFlags.NonPublic).Invoke(walker, null);
                Check(Mod.Walking, "walker activated");
                CheckOfficeExit();
                patron.SetMenu(true);
                SceneManager.LoadScene("Main");
            }
            catch (Exception ex)
            {
                Mod.Log("PATRON SMOKE FAIL " + ex);
                Debug.LogError("PATRON SMOKE FAIL " + ex);
                Application.Quit(1);
                yield break;
            }
            for (int i = 0; i < 30; i++) yield return null;
            try
            {
                Check(!Mod.Walking && !Mod.MenuOpen && Cursor.visible && Cursor.lockState == CursorLockMode.None, "scene transition releases walker and menu cursor");
                Mod.Log("PATRON SMOKE PASS");
                Debug.Log("PATRON SMOKE PASS");
                Application.Quit(0);
            }
            catch (Exception ex) { Mod.Log("PATRON SMOKE FAIL " + ex); Debug.LogError(ex); Application.Quit(1); }
        }

        static MonoBehaviour FindController(string name)
        {
            foreach (var b in Resources.FindObjectsOfTypeAll<MonoBehaviour>())
                if (b.gameObject.scene.IsValid() && b.GetType().Name == name) return b;
            throw new Exception("Missing controller " + name);
        }
        static void CheckOfficeExit()
        {
            var body = GameObject.Find("UFNMod.WalkerBody");
            var controller = body.GetComponent<CharacterController>();
            foreach (var target in new[] { new Vector3(-2f, -1f, -3f), new Vector3(-5f, -1f, -3f), new Vector3(-5f, -1f, -5f), new Vector3(-8f, -1f, -5f) })
            {
                for (int i = 0; i < 350; i++)
                {
                    var delta = target - body.transform.position;
                    delta.y = 0;
                    if (delta.magnitude < 0.08f) break;
                    controller.Move(Vector3.ClampMagnitude(delta, 0.04f) + Vector3.down * 0.02f);
                    Physics.SyncTransforms();
                }
                var remaining = target - body.transform.position; remaining.y = 0;
                Check(remaining.magnitude < 0.1f, "office exit waypoint " + target);
            }
            Check(body.transform.position.z < -4.5f && body.transform.position.x < -7.5f, "walk from office into restaurant");
        }
        static void Check(bool ok, string message)
        {
            if (!ok) throw new Exception(message);
            Mod.Log("Patron check PASS: " + message);
        }
    }

}
