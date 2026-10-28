using UnityEngine;

namespace UFNMod
{
    // The patcher redirects the game's UnityEngine.Input calls here. Members mirror the
    // Input names and signatures exactly; while walk mode is on the game sees no input.
    public static class InputGate
    {
        public static bool GetKeyDown(KeyCode key) => !Mod.BlockInput && Input.GetKeyDown(key);
        public static bool GetKey(KeyCode key) => !Mod.BlockInput && Input.GetKey(key);
        public static bool GetKeyUp(KeyCode key) => !Mod.BlockInput && Input.GetKeyUp(key);
        public static bool GetMouseButtonDown(int button) => !Mod.BlockInput && Input.GetMouseButtonDown(button);
        public static float GetAxis(string axis) => Mod.BlockInput ? 0f : Input.GetAxis(axis);
        public static bool anyKeyDown => !Mod.BlockInput && Input.anyKeyDown;
        public static int touchCount => Mod.BlockInput ? 0 : Input.touchCount;

        // Screen centre while walking, so edge panning and hover tooltips stay idle.
        public static Vector3 mousePosition => Mod.BlockInput ? new Vector3(Screen.width / 2f, Screen.height / 2f, 0f) : Input.mousePosition;
    }
}
