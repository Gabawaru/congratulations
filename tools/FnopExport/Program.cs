using CUE4Parse.FileProvider;
using CUE4Parse.UE4.Versions;
using Newtonsoft.Json;
using CUE4Parse.MappingsProvider.Usmap;
using CUE4Parse.FileProvider.Objects;
using CUE4Parse_Conversion;
using CUE4Parse_Conversion.Options;
using Newtonsoft.Json.Linq;
using CUE4Parse.UE4.Assets.Exports.Component.StaticMesh;
if(args.Length != 4) throw new ArgumentException("Usage: FnopExport <sourceRoot> <exports.json> <mappings.usmap> <outputDir>");
var root = Path.GetFullPath(args[0]);
var output = Path.GetFullPath(args[3]);
if (output.StartsWith(root + Path.DirectorySeparatorChar, StringComparison.OrdinalIgnoreCase) || output == root)
 throw new ArgumentException("Export outside the original sources");
Directory.CreateDirectory(Path.GetDirectoryName(Path.GetFullPath(args[1]))!);
using var provider = new MountedProvider(root);
provider.Initialize();
provider.SkipReferencedTextures = false;
provider.MappingsContainer = new FileUsmapTypeMappingsProvider(args[2]);
Console.WriteLine("Files " + provider.Files.Count);
foreach (var key in provider.Files.Keys.Where(k => k.EndsWith(".umap"))) Console.WriteLine(key);
var map = provider.Files.Keys.First(k => k.EndsWith("Cuarto_1.umap", StringComparison.OrdinalIgnoreCase));
var exports = provider.LoadPackage(map).GetExports().ToArray();
File.WriteAllText(args[1], JsonConvert.SerializeObject(exports, Formatting.Indented));
var data = JArray.Parse(File.ReadAllText(args[1]));
for (var i=0; i<exports.Length; i++)
 if (exports[i] is UStaticMeshComponent c)
 {
  if(c.AttachParent is { IsNull: false }) throw new InvalidOperationException("Attached component needs world transform");
  var t=c.GetRelativeTransform(); var q=t.Rotation;
  data[i]!["GltfRotation"]=JArray.FromObject(new[]{q.X,q.Z,q.Y,-q.W});
 }
var components = data.Where(e => (string?)e["Type"] == "StaticMeshComponent")
 .Where(e => ((string?)e["Properties"]?["StaticMesh"]?["ObjectPath"]) is string p &&
  (p.Contains("/GentlemensNightClub/") || p.Contains("/LPGenericPropsSet02/") || p.Contains("/StylizedKitchen/")))
 .ToArray();
Directory.CreateDirectory(output);
File.WriteAllText(Path.Combine(output, "static.json"), JsonConvert.SerializeObject(components, Formatting.Indented));
var paths = components.Select(e => (string)e["Properties"]!["StaticMesh"]!["ObjectPath"]!).Distinct();
// shortcut: this exporter only validates Cuarto_1's native static components; extend for another map.
if(components.Length != 91 || paths.Count() != 22) throw new InvalidDataException("Unexpected Cuarto_1 structure; check mappings before importing");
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
Directory.CreateDirectory(args[3]);
File.WriteAllText(Path.Combine(args[3], "mesh-materials.json"), JsonConvert.SerializeObject(meshMaterials,Formatting.Indented));
var materials = components.SelectMany(e => e["Properties"]?["OverrideMaterials"] as JArray ?? new JArray())
 .Where(e => e?.Type != JTokenType.Null).Select(e => (string)e["ObjectPath"]!).Distinct();
foreach(var objectPath in materials)
{
 var path = objectPath[..objectPath.LastIndexOf('.')] + ".uasset";
 var package = provider.LoadPackage(path);
 var mat = package.GetExports().First(e => e.ExportType.StartsWith("Material"));
 session.Add(mat);
}
await session.RunAsync(args[3], new ExportOptions(meshFormat: EMeshFormat.Gltf2));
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
