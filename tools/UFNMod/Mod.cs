using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Reflection;
using System.Runtime.CompilerServices;

namespace UFNMod
{
    // Called by the patched game at the start of Awake/Start of balance components.
    // Reads UFN-mod.ini next to the game .exe and adjusts serialized fields by name.
    //   [TypeName]            section = component type (base types apply too, e.g. AnimatronicBase)
    //   field = x1.5          multiply the game's value
    //   field = =300          replace the game's value
    //   field = x1 / empty    leave unchanged
    public static class Mod
    {
        static readonly ConditionalWeakTable<object, object> Applied = new ConditionalWeakTable<object, object>();
        static readonly HashSet<string> LoggedTypes = new HashSet<string>();
        static Dictionary<string, Dictionary<string, string>> _config;
        static string _root;

        public static void Apply(object component)
        {
            try
            {
                if (component == null || Applied.TryGetValue(component, out _)) return;
                Applied.Add(component, null);
                if (_config == null)
                {
                    Load();
                    // The JIT resolves UnityEngine when compiling StartFreeWalk, so a failure
                    // surfaces at this call site rather than inside its own try block.
                    try { StartFreeWalk(); }
                    catch (Exception ex) { Log("FreeWalk unavailable: " + ex.GetType().Name + " " + ex.Message); }
                }

                var chain = new List<Type>();
                for (var t = component.GetType(); t != null && t != typeof(object); t = t.BaseType) chain.Insert(0, t);

                if (LoggedTypes.Add(component.GetType().FullName)) LogOriginals(component, chain);

                // Base sections first so a more specific section wins on "=" overrides.
                foreach (var t in chain)
                {
                    if (!_config.TryGetValue(t.Name, out var entries)) continue;
                    foreach (var e in entries) SetField(component, t, e.Key, e.Value);
                }
            }
            catch (Exception ex)
            {
                Log("ERROR " + ex);
            }
        }

        internal static string Root => _root;

        // Called by the patcher at the start of every Jumpscare/TriggerJumpscare. Returns true to
        // cancel it: the attacker goes back to its starting state and the night carries on.
        public static bool SpareJumpscare(object attacker)
        {
            try
            {
                if (_config == null) Load();
                if (string.Equals(Setting("Mod", "noJumpscare", "true"), "false", StringComparison.OrdinalIgnoreCase)) return false;
                var t = attacker.GetType();
                var reset = t.GetMethod("ResetState", BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic, null, Type.EmptyTypes, null)
                    ?? t.GetMethod("ResetMusicBox", BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic, null, Type.EmptyTypes, null);
                if (reset != null && reset.ReturnType == typeof(void)) reset.Invoke(attacker, null);
                Log("Jumpscare cancelled: " + t.Name + (reset != null ? " -> " + reset.Name + "()" : " (no reset method)"));
            }
            catch (Exception ex) { Log("SpareJumpscare ERROR " + ex); }
            return true;
        }

        // True while walk mode is on; the game's input reads go through InputGate.
        public static bool Walking { get; internal set; }
        public static bool PatronActive { get; internal set; }
        public static bool MenuOpen { get; internal set; }
        public static bool BlockInput => Walking || MenuOpen;

        internal static string Setting(string section, string key, string fallback) =>
            _config != null && _config.TryGetValue(section, out var s) && s.TryGetValue(key, out var v) && v.Length > 0 ? v : fallback;

        internal static float SettingFloat(string section, string key, float fallback) =>
            float.TryParse(Setting(section, key, null), NumberStyles.Float, CultureInfo.InvariantCulture, out var f) ? f : fallback;

        // Kept out of Apply so the balance code still runs where UnityEngine is unavailable.
        [MethodImpl(MethodImplOptions.NoInlining)]
        static void StartFreeWalk()
        {
            try
            {
                Patron.Ensure();
                if (!string.Equals(Setting("FreeWalk", "enabled", "true"), "false", StringComparison.OrdinalIgnoreCase)) Walker.Ensure();
            }
            catch (Exception ex) { Log("FreeWalk unavailable: " + ex.GetType().Name + " " + ex.Message); }
        }

        static void Load()
        {
            _config = new Dictionary<string, Dictionary<string, string>>(StringComparer.OrdinalIgnoreCase);
            // .../<Game>_Data/Managed/UFNMod.dll -> game root
            _root = Path.GetFullPath(Path.Combine(Path.GetDirectoryName(typeof(Mod).Assembly.Location), "..", ".."));
            var path = Path.Combine(_root, "UFN-mod.ini");
            File.WriteAllText(Path.Combine(_root, "UFN-mod.log"), "UFN-mod " + DateTime.Now + "\n");
            if (!File.Exists(path)) { Log("No UFN-mod.ini found at " + path); return; }

            Dictionary<string, string> section = null;
            foreach (var raw in File.ReadAllLines(path))
            {
                var line = raw;
                var hash = line.IndexOfAny(new[] { ';', '#' });
                if (hash >= 0) line = line.Substring(0, hash);
                line = line.Trim();
                if (line.Length == 0) continue;
                if (line.StartsWith("[") && line.EndsWith("]"))
                {
                    var name = line.Substring(1, line.Length - 2).Trim();
                    if (!_config.TryGetValue(name, out section))
                        _config[name] = section = new Dictionary<string, string>(StringComparer.Ordinal);
                    continue;
                }
                var eq = line.IndexOf('=');
                if (eq <= 0 || section == null) continue;
                section[line.Substring(0, eq).Trim()] = line.Substring(eq + 1).Trim();
            }
            Log("Loaded " + path);
        }

        static void SetField(object component, Type declaring, string name, string spec)
        {
            if (spec.Length == 0 || spec == "x1" || spec == "x1.0") return;
            FieldInfo f = null;
            for (var t = declaring; f == null && t != null; t = t.BaseType)
                f = t.GetField(name, BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.DeclaredOnly);
            if (f == null) { Log("Unknown field " + declaring.Name + "." + name); return; }

            bool multiply = spec.StartsWith("x") || spec.StartsWith("*");
            var text = spec.TrimStart('x', '*', '=').Trim();
            var before = f.GetValue(component);
            object after;

            if (f.FieldType == typeof(bool))
            {
                if (multiply || !bool.TryParse(text, out var b)) { Log("Bad bool for " + name + ": " + spec); return; }
                after = b;
            }
            else
            {
                if (!double.TryParse(text, NumberStyles.Float, CultureInfo.InvariantCulture, out var v)) { Log("Bad number for " + name + ": " + spec); return; }
                if (f.FieldType == typeof(float)) after = (float)(multiply ? (float)before * v : v);
                else if (f.FieldType == typeof(int)) after = (int)Math.Round(multiply ? (int)before * v : v);
                else { Log("Unsupported type for " + name + ": " + f.FieldType.Name); return; }
            }

            f.SetValue(component, after);
            Log(component.GetType().Name + "." + name + ": " + Fmt(before) + " -> " + Fmt(after));
        }

        static void LogOriginals(object component, List<Type> chain)
        {
            var parts = new List<string>();
            foreach (var t in chain)
                foreach (var f in t.GetFields(BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.DeclaredOnly))
                    if (f.FieldType == typeof(float) || f.FieldType == typeof(int) || f.FieldType == typeof(bool))
                        parts.Add(f.Name + "=" + Fmt(f.GetValue(component)));
            Log("[original " + component.GetType().Name + "] " + string.Join(", ", parts));
        }

        static string Fmt(object v) => v is IFormattable fv ? fv.ToString(null, CultureInfo.InvariantCulture) : v?.ToString();

        internal static void Log(string msg)
        {
            try { if (_root != null) File.AppendAllText(Path.Combine(_root, "UFN-mod.log"), msg + "\n"); } catch { }
        }
    }
}
