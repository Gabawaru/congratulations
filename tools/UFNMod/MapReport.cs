using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text;
using UnityEngine;

namespace UFNMod
{
    // Writes UFN-map.txt: what the level contains and where the walkable floor has holes,
    // so missing pieces can be built in the right places.
    static class MapReport
    {
        const float Cell = 1f;

        static IEnumerable<Renderer> LevelRenderers() =>
            Object.FindObjectsOfType<Renderer>().Where(r => r.enabled && r.gameObject.activeInHierarchy
                && (r is MeshRenderer || r is SkinnedMeshRenderer) && r.gameObject.layer != 5 /* UI */
                && !r.name.StartsWith("UFNMod."));

        internal static bool TryLevelBounds(out Bounds bounds)
        {
            bounds = default;
            bool any = false;
            foreach (var r in LevelRenderers())
            {
                var b = r.bounds;
                if (b.size.magnitude > 500f) continue; // skyboxes, giant backdrops
                if (!any) { bounds = b; any = true; } else bounds.Encapsulate(b);
            }
            return any;
        }

        // Most common height hit when casting down from the given height (below the roof,
        // which would otherwise be the first surface hit): the main floor at that level.
        internal static float FloorHeight(Bounds b, float fromY)
        {
            var heights = new Dictionary<int, int>();
            foreach (var p in Grid(b, 2f))
                if (Physics.Raycast(new Vector3(p.x, fromY, p.y), Vector3.down, out var hit, fromY - b.min.y + 5f, ~0, QueryTriggerInteraction.Ignore))
                {
                    var key = Mathf.RoundToInt(hit.point.y * 10f);
                    heights[key] = heights.TryGetValue(key, out var n) ? n + 1 : 1;
                }
            return heights.Count == 0 ? b.min.y : heights.OrderByDescending(kv => kv.Value).First().Key / 10f;
        }

        internal static void Write(string root, Camera gameCamera)
        {
            if (root == null) return;
            var sb = new StringBuilder();
            var scene = UnityEngine.SceneManagement.SceneManager.GetActiveScene();
            sb.AppendLine("UFN map report - scene " + scene.name + " (" + scene.path + ")");
            if (gameCamera != null) sb.AppendLine("game camera " + gameCamera.name + " at " + V(gameCamera.transform.position) + " rot " + V(gameCamera.transform.eulerAngles));
            if (!TryLevelBounds(out var b)) { sb.AppendLine("no level geometry found"); File.WriteAllText(Path.Combine(root, "UFN-map.txt"), sb.ToString()); return; }
            Physics.SyncTransforms();
            var scanY = gameCamera != null ? gameCamera.transform.position.y + 1f : b.max.y - 0.5f;
            var floorY = FloorHeight(b, scanY);
            sb.AppendLine("level bounds min " + V(b.min) + " max " + V(b.max) + " ; main floor y=" + F(floorY));

            // Large meshes (the level block): collider state and an OBJ export for offline analysis.
            sb.AppendLine().AppendLine("== large meshes");
            foreach (var filter in Object.FindObjectsOfType<MeshFilter>())
            {
                var r = filter.GetComponent<Renderer>();
                if (filter.sharedMesh == null || r == null || r.bounds.size.magnitude < 20f) continue;
                var mesh = filter.sharedMesh;
                var col = filter.GetComponent<Collider>();
                sb.AppendLine($"  {Path_(filter.transform)} layer={filter.gameObject.layer}({LayerMask.LayerToName(filter.gameObject.layer)}) readable={mesh.isReadable} verts={mesh.vertexCount} submeshes={mesh.subMeshCount} scale={V(filter.transform.lossyScale)}"
                    + $" collider={(col == null ? "none" : col.GetType().Name + " enabled=" + col.enabled + " trigger=" + col.isTrigger + (col is MeshCollider mc ? " convex=" + mc.convex + " mesh=" + (mc.sharedMesh != null) : ""))}");
                if (mesh.isReadable) ExportObj(Path.Combine(root, "UFN-" + filter.name + ".obj"), filter, sb);
            }

            // Everything a vertical line crosses under the game camera, all layers.
            if (gameCamera != null)
            {
                var p = gameCamera.transform.position;
                sb.AppendLine().AppendLine($"== column under camera x={F(p.x)} z={F(p.z)} (down from top, all layers)");
                foreach (var h in Physics.RaycastAll(new Vector3(p.x, b.max.y + 1f, p.z), Vector3.down, b.size.y + 10f, ~0, QueryTriggerInteraction.Collide).OrderByDescending(h => h.point.y))
                    sb.AppendLine($"  y={F(h.point.y)} normal={V(h.normal)} {Path_(h.collider.transform)} ({h.collider.GetType().Name}{(h.collider.isTrigger ? ", trigger" : "")}, layer {h.collider.gameObject.layer})");
                sb.AppendLine("  -- up from bottom");
                foreach (var h in Physics.RaycastAll(new Vector3(p.x, b.min.y - 1f, p.z), Vector3.up, b.size.y + 10f, ~0, QueryTriggerInteraction.Collide).OrderBy(h => h.point.y))
                    sb.AppendLine($"  y={F(h.point.y)} normal={V(h.normal)} {Path_(h.collider.transform)}");
            }

            sb.AppendLine().AppendLine("== cameras");
            foreach (var c in Camera.allCameras.Concat(Object.FindObjectsOfType<Camera>(true)).Distinct())
                sb.AppendLine($"  {Path_(c.transform)}  pos {V(c.transform.position)}  rot {V(c.transform.eulerAngles)}  enabled={c.isActiveAndEnabled}  rt={(c.targetTexture != null)}");

            sb.AppendLine().AppendLine("== objects (grouped by top-level parent)");
            foreach (var g in LevelRenderers().GroupBy(r => Group(r.transform)).OrderBy(g => g.Key))
            {
                var gb = g.First().bounds;
                foreach (var r in g) gb.Encapsulate(r.bounds);
                var colliders = g.Count(r => r.GetComponent<Collider>() != null);
                sb.AppendLine($"  {g.Key}  renderers={g.Count()} withCollider={colliders}  min {V(gb.min)} max {V(gb.max)}");
            }

            // Walkability grid: '#' floor near main height, '^' higher surface, '.' hole (nothing below).
            sb.AppendLine().AppendLine($"== floor map seen from y={F(scanY)}, {Cell}m cells, x left->right {F(b.min.x)}..{F(b.max.x)}, z top->bottom {F(b.max.z)}..{F(b.min.z)}");
            sb.AppendLine("   # = floor   ^ = higher surface (furniture/stairs)   . = hole, nothing to stand on");
            for (var z = b.max.z; z >= b.min.z; z -= Cell)
            {
                var line = new StringBuilder("  ");
                for (var x = b.min.x; x <= b.max.x; x += Cell)
                {
                    if (!Physics.Raycast(new Vector3(x, scanY, z), Vector3.down, out var hit, scanY - b.min.y + 5f, ~0, QueryTriggerInteraction.Ignore) || hit.collider.name.StartsWith("Floor") && hit.collider.transform.parent?.name == "UFNMod.SafetyNet")
                        line.Append('.');
                    else line.Append(hit.point.y > floorY + 0.4f ? '^' : '#');
                }
                sb.AppendLine(line.ToString());
            }

            File.WriteAllText(Path.Combine(root, "UFN-map.txt"), sb.ToString());
            Mod.Log("FreeWalk: wrote UFN-map.txt");
        }

        // World-space OBJ, one group per submesh.
        static void ExportObj(string path, MeshFilter filter, StringBuilder report)
        {
            var mesh = filter.sharedMesh;
            var m = filter.transform.localToWorldMatrix;
            using (var w = new StreamWriter(path))
            {
                w.WriteLine("# " + Path_(filter.transform) + " world space");
                foreach (var v in mesh.vertices)
                {
                    var p = m.MultiplyPoint3x4(v);
                    w.WriteLine("v " + F4(p.x) + " " + F4(p.y) + " " + F4(p.z));
                }
                for (int s = 0; s < mesh.subMeshCount; s++)
                {
                    w.WriteLine("g submesh" + s);
                    var t = mesh.GetTriangles(s);
                    for (int i = 0; i + 2 < t.Length; i += 3)
                        w.WriteLine("f " + (t[i] + 1) + " " + (t[i + 1] + 1) + " " + (t[i + 2] + 1));
                }
            }
            report.AppendLine("    exported " + Path.GetFileName(path));
        }

        static string F4(float f) => f.ToString("0.####", CultureInfo.InvariantCulture);

        static IEnumerable<Vector2> Grid(Bounds b, float step)
        {
            for (var x = b.min.x; x <= b.max.x; x += step)
                for (var z = b.min.z; z <= b.max.z; z += step)
                    yield return new Vector2(x, z);
        }

        static string Group(Transform t)
        {
            while (t.parent != null && t.parent.parent != null) t = t.parent;
            return Path_(t);
        }

        static string Path_(Transform t) => t.parent == null ? t.name : t.parent.name + "/" + t.name;
        static string F(float f) => f.ToString("0.##", CultureInfo.InvariantCulture);
        static string V(Vector3 v) => $"({F(v.x)}, {F(v.y)}, {F(v.z)})";
    }
}
