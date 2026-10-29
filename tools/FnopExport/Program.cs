using CUE4Parse.FileProvider;
using CUE4Parse.UE4.Versions;
using Newtonsoft.Json;
using CUE4Parse.MappingsProvider.Usmap;
using CUE4Parse.FileProvider.Objects;
using CUE4Parse_Conversion;
using CUE4Parse_Conversion.Options;
using Newtonsoft.Json.Linq;
using CUE4Parse.UE4.Assets.Exports.Component.StaticMesh;
if(args.Length != 4) throw new ArgumentException("Usage: FnopExport <sourceRoot> <map name, e.g. Cuarto_1> <mappings.usmap> <outputDir>");
var root = Path.GetFullPath(args[0]);
var output = Path.GetFullPath(args[3]);
if (output.StartsWith(root + Path.DirectorySeparatorChar, StringComparison.OrdinalIgnoreCase) || output == root)
 throw new ArgumentException("Export outside the original sources");
using var provider = new MountedProvider(root);
provider.Initialize();
provider.SkipReferencedTextures = false;
provider.MappingsContainer = new FileUsmapTypeMappingsProvider(args[2]);
var map = provider.Files.Keys.First(k => k.EndsWith("/" + args[1] + ".umap", StringComparison.OrdinalIgnoreCase));
var exports = provider.LoadPackage(map).GetExports().ToArray();
var data = JArray.Parse(JsonConvert.SerializeObject(exports));
// Components attached to a Blueprint actor (disco lights, mirror ball, VIP pass) would need their parent chain: left out.
var attached = new HashSet<int>();
for (var i=0; i<exports.Length; i++)
 if (exports[i] is UStaticMeshComponent c)
 {
  if(c.AttachParent is { IsNull: false }) { attached.Add(i); continue; }
  var t=c.GetRelativeTransform(); var q=t.Rotation;
  data[i]!["GltfRotation"]=JArray.FromObject(new[]{q.X,q.Z,q.Y,-q.W});
 }
// Furniture and architecture libraries, plus the engine cubes the Salon uses as neon strips. The adult props
// (1_SALON/Modelo_DEco) and characters are not decor and stay out.
static bool Decor(string p) => p.Contains("/GentlemensNightClub/") || p.Contains("/LPGenericPropsSet02/") || p.Contains("/StylizedKitchen/") || p.Contains("/BasicShapes/Cube.");
static bool Shown(JToken p) => (bool?)p["bHiddenInGame"] != true && (bool?)p["bVisible"] != false;
var components = data.Select((e, i) => (e, i))
 .Where(x => (string?)x.e["Type"] == "StaticMeshComponent" && !attached.Contains(x.i) && Shown(x.e["Properties"]!))
 .Where(x => ((string?)x.e["Properties"]?["StaticMesh"]?["ObjectPath"]) is string p && Decor(p))
 .Select(x => x.e).ToArray();
Console.WriteLine($"{args[1]}: {components.Length} placements, {attached.Count} attached components left out");
Directory.CreateDirectory(output);
File.WriteAllText(Path.Combine(output, "static.json"), JsonConvert.SerializeObject(components, Formatting.Indented));
var lights = data.Where(e => (string?)e["Type"] is "PointLightComponent" or "SpotLightComponent")
 .Where(e => e["Properties"]?["AttachParent"] == null && Shown(e["Properties"]!)).Select(e => e["Properties"]).ToArray();
File.WriteAllText(Path.Combine(output, "lights.json"), JsonConvert.SerializeObject(lights, Formatting.Indented));
var start = data.FirstOrDefault(e => (string?)e["Type"] == "CapsuleComponent" && ((string?)e["Outer"]?["ObjectName"])?.Contains("PlayerStart") == true);
if (start != null) File.WriteAllText(Path.Combine(output, "spawn.json"), start["Properties"]!["RelativeLocation"]!.ToString());
var paths = components.Select(e => (string)e["Properties"]!["StaticMesh"]!["ObjectPath"]!).Distinct().ToArray();
if (paths.Length == 0) throw new InvalidDataException("No decor found; check mappings before importing");
var session = new ExportSession();
var meshMaterials = new Dictionary<string,object>();
foreach (var objectPath in paths)
{
 var path = objectPath[..objectPath.LastIndexOf('.')] + ".uasset";
 var mesh = provider.LoadPackage(path).GetExports().First(e => e.ExportType == "StaticMesh");
 session.Add(mesh);
 var staticMesh = (CUE4Parse.UE4.Assets.Exports.StaticMesh.UStaticMesh)mesh;
 meshMaterials[objectPath] = staticMesh.StaticMaterials.Select(s => s.MaterialInterface == null ? null : JObject.FromObject(s.MaterialInterface)["ObjectPath"]?.ToString()).ToArray();
 Console.WriteLine("QUEUE " + path);
}
File.WriteAllText(Path.Combine(output, "mesh-materials.json"), JsonConvert.SerializeObject(meshMaterials,Formatting.Indented));
var materials = components.SelectMany(e => e["Properties"]?["OverrideMaterials"] as JArray ?? new JArray())
 .Where(e => e?.Type != JTokenType.Null).Select(e => (string)e["ObjectPath"]!).Distinct();
foreach(var objectPath in materials)
{
 var path = objectPath[..objectPath.LastIndexOf('.')] + ".uasset";
 var package = provider.LoadPackage(path);
 var mat = package.GetExports().First(e => e.ExportType.StartsWith("Material"));
 session.Add(mat);
}
await session.RunAsync(output, new ExportOptions(meshFormat: EMeshFormat.Gltf2));
foreach (var objectPath in paths)
 if (!File.Exists(Path.Combine(output, objectPath[..objectPath.LastIndexOf('.')] + ".glb")))
  throw new IOException("Mesh export missing: " + objectPath);
Console.WriteLine("EXPORT DONE");

class MountedProvider(string root) : DefaultFileProvider(root, SearchOption.AllDirectories, new VersionContainer(EGame.GAME_UE5_3), StringComparer.OrdinalIgnoreCase)
{
    public override void Initialize()
    {
        var dir = new DirectoryInfo(root);
        Files.AddFiles(dir.EnumerateFiles("*", SearchOption.AllDirectories).ToDictionary(f => Path.GetRelativePath(root, f.FullName).Replace('\\', '/'), f => (GameFile)new OsGameFile(dir, f, "", Versions), StringComparer.OrdinalIgnoreCase));
    }
}
