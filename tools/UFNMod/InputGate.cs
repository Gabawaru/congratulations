using UnityEngine;

namespace UFNMod
{
    // The patcher redirects the game's UnityEngine.Input calls here. Members mirror the
    // Input names and signatures exactly; while walk mode is on the game sees no input.
    public static class InputGate
    {
        public static bool GetKeyDown(KeyCode key) => !Mod.Walking && Input.GetKeyDown(key);
        public static bool GetKey(KeyCode key) => !Mod.Walking && Input.GetKey(key);
        public static bool GetKeyUp(KeyCode key) => !Mod.Walking && Input.GetKeyUp(key);
        public static bool GetMouseButtonDown(int button) => !Mod.Walking && Input.GetMouseButtonDown(button);
        public static float GetAxis(string axis) => Mod.Walking ? 0f : Input.GetAxis(axis);
        public static bool anyKeyDown => !Mod.Walking && Input.anyKeyDown;
        public static int touchCount => Mod.Walking ? 0 : Input.touchCount;

        // Screen centre while walking, so edge panning and hover tooltips stay idle.
        public static Vector3 mousePosition => Mod.Walking ? new Vector3(Screen.width / 2f, Screen.height / 2f, 0f) : Input.mousePosition;
    }
}
