using System.Text;
using Mono.Cecil;
using Mono.Cecil.Cil;

// Usage: Patcher <original Managed dir> <modded game root> <UFNMod.dll>
// Injects `UFNMod.Mod.Apply(this)` at the start of Awake/OnEnable/Start of the balance
// components, writes the patched Assembly-CSharp.dll and a default UFN-mod.ini.

var srcManaged = args[0];
var gameRoot = args[1];
var helperPath = args[2];
var dstManaged = Directory.GetDirectories(gameRoot, "*_Data").Single() + "/Managed";

string[] roots = ["SettingsManager", "SceneLoader", "HUDController", "PowerModeManager", "PowerOutManager", "AnimatronicManager", "AnimatronicBase", "MusicBox"];
string[] lifecycle = ["Awake", "OnEnable", "Start"];
// Runtime state and the cheat-menu flags are not exposed in the .ini.
string[] excluded = ["CheatFrozen", "FreezeTime", "FreezePower", "FreezeDepletion", "IsDead", "autoFindByName", "usePlayerPrefs"];

var resolver = new DefaultAssemblyResolver();
resolver.AddSearchDirectory(srcManaged);
var module = ModuleDefinition.ReadModule(Path.Combine(srcManaged, "Assembly-CSharp.dll"),
    new ReaderParameters { AssemblyResolver = resolver, InMemory = true });

if (module.AssemblyReferences.Any(r => r.Name == "UFNMod"))
    throw new InvalidOperationException("Input is already patched; use the original Assembly-CSharp.dll.");

var helper = ModuleDefinition.ReadModule(helperPath);
var applyDef = helper.GetType("UFNMod.Mod").Methods.Single(m => m.Name == "Apply");
var apply = module.ImportReference(applyDef);

bool IsTarget(TypeDefinition t)
{
    for (var cur = t; cur != null; cur = cur.BaseType?.Resolve())
        if (roots.Contains(cur.Name)) return true;
    return false;
}

var targets = module.Types.Where(IsTarget).ToList();
var ini = new StringBuilder();
ini.AppendLine("; UFN-mod - reglages d'equilibrage (Ultimate Freaky Night, copie perso)");
ini.AppendLine(";   champ = x1.5   multiplie la valeur du jeu");
ini.AppendLine(";   champ = =300   remplace la valeur du jeu");
ini.AppendLine(";   champ = x1     (ou vide) garde la valeur d'origine");
ini.AppendLine("; Les valeurs reelles du jeu sont ecrites dans UFN-mod.log au lancement.");
ini.AppendLine("; Une section de base (ex. AnimatronicBase) s'applique a tous les animatroniques.");

foreach (var type in targets)
{
    var injected = new List<string>();
    foreach (var name in lifecycle)
    {
        var m = type.Methods.FirstOrDefault(x => x.Name == name && !x.IsStatic && x.Parameters.Count == 0 && x.HasBody);
        if (m == null) continue;
        var il = m.Body.GetILProcessor();
        var first = m.Body.Instructions[0];
        il.InsertBefore(first, il.Create(OpCodes.Ldarg_0));
        il.InsertBefore(first, il.Create(OpCodes.Call, apply));
        injected.Add(name);
    }
    Console.WriteLine($"{type.Name,-22} base={type.BaseType?.Name,-18} patched: {(injected.Count > 0 ? string.Join(", ", injected) : "(inherits)")}");

    var fields = type.Fields.Where(f => !f.IsStatic && !f.Name.StartsWith('_') && !f.Name.Contains('<')
            && !f.Name.StartsWith("is") && !f.Name.StartsWith("current") && !excluded.Contains(f.Name)
            && f.FieldType.FullName is "System.Single" or "System.Int32" or "System.Boolean")
        .ToList();
    if (fields.Count == 0) continue;
    ini.AppendLine().AppendLine($"[{type.Name}]");
    foreach (var f in fields)
        ini.AppendLine(f.FieldType.FullName == "System.Boolean" ? $"{f.Name} = " : $"{f.Name} = x1");
}

ini.AppendLine().AppendLine("; Mode marche (F8) : voir LISEZMOI.txt").AppendLine("[FreeWalk]").AppendLine("enabled = true").AppendLine("key = F8").AppendLine("walkSpeed = 2.5").AppendLine("runSpeed = 5").AppendLine("jumpSpeed = 4").AppendLine("mouseSensitivity = 2").AppendLine("eyeHeight = 1.6").AppendLine("addColliders = true").AppendLine("flashlight = true").AppendLine("flashlightKey = F").AppendLine("flashlightIntensity = 2.5").AppendLine("flashlightRange = 25").AppendLine("flashlightAngle = 60");

// Safety net: a target whose whole chain has no lifecycle method gets an Awake.
foreach (var type in targets)
{
    bool hasLifecycle = false;
    for (var cur = type; cur != null && !hasLifecycle; cur = cur.BaseType?.Resolve())
        hasLifecycle = cur.Methods.Any(x => lifecycle.Contains(x.Name) && x.HasBody);
    if (hasLifecycle) continue;
    var awake = new MethodDefinition("Awake", MethodAttributes.Private | MethodAttributes.HideBySig, module.TypeSystem.Void);
    var il = awake.Body.GetILProcessor();
    il.Emit(OpCodes.Ldarg_0); il.Emit(OpCodes.Call, apply); il.Emit(OpCodes.Ret);
    type.Methods.Add(awake);
    Console.WriteLine($"{type.Name,-22} added Awake");
}

// Route the game's UnityEngine.Input reads through UFNMod.InputGate so walk mode can mute them.
// The cheat menu and the third-party loading-screen asset are left untouched.
var gate = helper.GetType("UFNMod.InputGate");
string Sig(MethodReference m) => m.Name + "(" + string.Join(",", m.Parameters.Select(p => p.ParameterType.FullName)) + ")";
var gateMethods = gate.Methods.Where(m => m.IsStatic && m.IsPublic).ToDictionary(Sig);
var redirected = new Dictionary<string, int>();
foreach (var type in module.GetTypes())
{
    if (type.Name == "CheatMenu" || type.DeclaringType?.Name == "CheatMenu" || (type.Namespace ?? "").StartsWith("Michsky")) continue;
    foreach (var m in type.Methods.Where(m => m.HasBody))
        foreach (var ins in m.Body.Instructions)
        {
            if (ins.OpCode != OpCodes.Call || ins.Operand is not MethodReference target || target.DeclaringType.FullName != "UnityEngine.Input") continue;
            if (!gateMethods.TryGetValue(Sig(target), out var replacement)) continue;
            ins.Operand = module.ImportReference(replacement);
            var key = $"{type.Name}.{m.Name}";
            redirected[key] = redirected.GetValueOrDefault(key) + 1;
        }
}
foreach (var (k, n) in redirected.OrderBy(kv => kv.Key)) Console.WriteLine($"input gate  {k} ({n})");

// `if (UFNMod.Mod.SpareJumpscare(this)) return;` at the start of every jumpscare entry point,
// before the scream, the screen blackout and the death sequence.
var spare = module.ImportReference(helper.GetType("UFNMod.Mod").Methods.Single(m => m.Name == "SpareJumpscare"));
foreach (var type in module.GetTypes())
    foreach (var m in type.Methods.Where(m => m.HasBody && !m.IsStatic && m.ReturnType.FullName == "System.Void"
                 && (m.Name == "Jumpscare" || m.Name == "TriggerJumpscare")))
    {
        var il = m.Body.GetILProcessor();
        var first = m.Body.Instructions[0];
        il.InsertBefore(first, il.Create(OpCodes.Ldarg_0));
        il.InsertBefore(first, il.Create(OpCodes.Call, spare));
        il.InsertBefore(first, il.Create(OpCodes.Brfalse, first));
        il.InsertBefore(first, il.Create(OpCodes.Ret));
        Console.WriteLine($"no-death    {type.Name}.{m.Name}({string.Join(", ", m.Parameters.Select(p => p.ParameterType.Name))})");
    }

// Survival controllers keep their original state while the restaurant sandbox owns the scene.
var patronActive = module.ImportReference(helper.GetType("UFNMod.Mod").Methods.Single(m => m.Name == "get_PatronActive"));
foreach (var type in module.Types.Where(t => new[] { "AnimatronicBase", "HUDController", "MusicBox", "PowerModeManager" }.Contains(t.Name)))
{
    var update = type.Methods.Single(m => m.Name == "Update" && m.HasBody);
    var il = update.Body.GetILProcessor();
    var first = update.Body.Instructions[0];
    il.InsertBefore(first, il.Create(OpCodes.Call, patronActive));
    il.InsertBefore(first, il.Create(OpCodes.Brfalse, first));
    il.InsertBefore(first, il.Create(OpCodes.Ret));
    Console.WriteLine("patron pause " + type.Name + ".Update");
}

// Keep active iterator state intact, including an attack already waiting when Patron was enabled.
foreach (var owner in module.Types.Where(t => IsTarget(t) && t.Name != "SettingsManager" && t.Name != "SceneLoader"))
    foreach (var iterator in owner.NestedTypes.Where(t => t.Interfaces.Any(i => i.InterfaceType.FullName == "System.Collections.IEnumerator")))
    {
        var next = iterator.Methods.SingleOrDefault(m => m.Name == "MoveNext" && m.HasBody && m.ReturnType.FullName == "System.Boolean");
        if (next == null) continue;
        var il = next.Body.GetILProcessor();
        var first = next.Body.Instructions[0];
        il.InsertBefore(first, il.Create(OpCodes.Call, patronActive));
        il.InsertBefore(first, il.Create(OpCodes.Brfalse, first));
        il.InsertBefore(first, il.Create(OpCodes.Ldc_I4_1));
        il.InsertBefore(first, il.Create(OpCodes.Ret));
        Console.WriteLine("patron hold " + iterator.FullName);
    }

module.Write(Path.Combine(dstManaged, "Assembly-CSharp.dll"));
File.Copy(helperPath, Path.Combine(dstManaged, "UFNMod.dll"), overwrite: true);
var iniPath = Path.Combine(gameRoot, "UFN-mod.ini");
if (!File.Exists(iniPath)) File.WriteAllText(iniPath, ini.ToString());
Console.WriteLine($"Patched -> {dstManaged}\\Assembly-CSharp.dll ; ini -> {iniPath}");
