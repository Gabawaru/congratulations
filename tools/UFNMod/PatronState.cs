using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;

namespace UFNMod
{
    public sealed class PatronState
    {
        public static readonly string[] Staff = { "Bonfie", "Chiku", "Fexa", "Frenni", "Type 0", "Marie" };
        public static readonly string[] Jobs = { "Accueil", "Salle", "Cuisine", "Pause" };
        public bool Enabled = true;
        public bool Open;
        public readonly Dictionary<string, string> Roles = new Dictionary<string, string>();
        public readonly Dictionary<string, float[]> Stations = new Dictionary<string, float[]>();

        public PatronState() { foreach (var name in Staff) Roles[name] = "Pause"; }

        public static PatronState Load(string path)
        {
            var state = new PatronState();
            if (!File.Exists(path)) return state;
            var seen = new HashSet<string>();
            foreach (var line in File.ReadAllLines(path))
            {
                int eq = line.IndexOf('=');
                if (eq < 1) throw new InvalidDataException("Ligne de sauvegarde invalide.");
                string key = line.Substring(0, eq), value = line.Substring(eq + 1);
                if (!seen.Add(key)) throw new InvalidDataException("Cle dupliquee : " + key);
                if (key == "version") { if (value != "1") throw new InvalidDataException("Version inconnue."); }
                else if (key == "enabled") state.Enabled = bool.Parse(value);
                else if (key == "open") state.Open = bool.Parse(value);
                else if (key.StartsWith("role.")) state.Roles[key.Substring(5)] = value;
                else if (key.StartsWith("station."))
                {
                    var parts = value.Split(',');
                    if (parts.Length != 3) throw new InvalidDataException("Poste invalide.");
                    var xyz = new float[3];
                    for (int i = 0; i < 3; i++) xyz[i] = float.Parse(parts[i], CultureInfo.InvariantCulture);
                    state.Stations[key.Substring(8)] = xyz;
                }
                else throw new InvalidDataException("Cle inconnue : " + key);
            }
            if (!seen.Contains("version") || !seen.Contains("enabled") || !seen.Contains("open"))
                throw new InvalidDataException("Sauvegarde incomplete.");
            foreach (var name in Staff) if (!seen.Contains("role." + name)) throw new InvalidDataException("Equipe incomplete.");
            state.Validate();
            return state;
        }

        public void Validate()
        {
            if (Roles.Count != Staff.Length) throw new InvalidDataException("Equipe inconnue.");
            foreach (var name in Staff)
                if (!Roles.TryGetValue(name, out var job) || Array.IndexOf(Jobs, job) < 0)
                    throw new InvalidDataException("Affectation invalide : " + name);
            foreach (var station in Stations)
            {
                if (Array.IndexOf(Jobs, station.Key) < 0 || station.Value == null || station.Value.Length != 3)
                    throw new InvalidDataException("Poste inconnu.");
                foreach (var coordinate in station.Value)
                    if (float.IsNaN(coordinate) || float.IsInfinity(coordinate) || Math.Abs(coordinate) > 10000f)
                        throw new InvalidDataException("Coordonnees invalides.");
            }
        }

        public void Save(string path)
        {
            Validate();
            var lines = new List<string> { "version=1", "enabled=" + Enabled, "open=" + Open };
            foreach (var name in Staff) lines.Add("role." + name + "=" + Roles[name]);
            foreach (var pair in Stations)
                lines.Add("station." + pair.Key + "=" + string.Join(",", Array.ConvertAll(pair.Value, f => f.ToString("R", CultureInfo.InvariantCulture))));
            string temp = path + ".tmp";
            File.WriteAllLines(temp, lines);
            if (File.Exists(path)) File.Replace(temp, path, path + ".bak");
            else File.Move(temp, path);
        }
    }
}
