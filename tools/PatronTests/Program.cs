using UFNMod;

var folder = Path.Combine(Path.GetTempPath(), "UFN-Patron-" + Guid.NewGuid());
Directory.CreateDirectory(folder);
var path = Path.Combine(folder, "state.txt");
void Check(bool condition, string message) { if (!condition) throw new Exception(message); }
void Reject(Action action) { bool rejected = false; try { action(); } catch (Exception ex) when (ex is InvalidDataException || ex is FormatException) { rejected = true; } Check(rejected, "Invalid data accepted"); }
var state = PatronState.Load(path);
Check(state.Enabled && !state.Open && state.Roles.Count == 6, "Defaults");
state.Open = true;
state.Roles["Chiku"] = "Cuisine";
state.Stations["Cuisine"] = new[] { -12.5f, -1f, 6.25f };
state.Save(path);
var loaded = PatronState.Load(path);
Check(loaded.Open && loaded.Roles["Chiku"] == "Cuisine" && loaded.Stations["Cuisine"][0] == -12.5f, "Roundtrip");
state.Open = false;
state.Save(path);
Check(PatronState.Load(path + ".bak").Open && !PatronState.Load(path).Open, "Atomic backup");
var valid = File.ReadAllText(path);
state.Roles["Chiku"] = "INVALID";
Reject(() => state.Save(path));
Check(File.ReadAllText(path) == valid, "Invalid write changed save");
foreach (var bad in new[] { "", "version=1", valid.Replace("Pause", "Unknown"), valid + "station.Salle=NaN,0,0\n", valid + "station.Salle=1,2\n", valid + "open=True\n", valid.Replace("role.Marie=Pause", "role.Unknown=Pause") })
{
    File.WriteAllText(path, bad);
    Reject(() => PatronState.Load(path));
    Check(File.ReadAllText(path) == bad, "Bad save overwritten");
}
Console.WriteLine("PASS: defaults, roundtrip, atomic backup, validation, corrupt save preservation (7 cases)");
