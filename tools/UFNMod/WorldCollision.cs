using System;
using System.IO;
using UnityEngine;
using UnityEngine.Rendering;

namespace UFNMod
{
    // The level meshes are not CPU-readable in the build, so Unity cannot cook colliders for
    // them. UFN-collision.bin (built offline by tools/build_collision.py from the game's
    // assets) holds their world-space triangles; this turns it into a real MeshCollider.
    static class WorldCollision
    {
        const string SceneName = "Map";
        static Mesh _mesh;

        internal static MeshCollider Create(string root)
        {
            if (UnityEngine.SceneManagement.SceneManager.GetActiveScene().name != SceneName) return null;
            if (_mesh == null && !Load(Path.Combine(root, "UFN-collision.bin"))) return null;
            var go = new GameObject("UFNMod.WorldCollision");
            var collider = go.AddComponent<MeshCollider>();
            // Keep both windings: mesh cleaning would drop the reversed copies.
            collider.cookingOptions = MeshColliderCookingOptions.CookForFasterSimulation
                | MeshColliderCookingOptions.WeldColocatedVertices | MeshColliderCookingOptions.UseFastMidphase;
            collider.sharedMesh = _mesh;
            collider.enabled = false;
            return collider;
        }

        static bool Load(string path)
        {
            if (!File.Exists(path)) { Mod.Log("FreeWalk: " + path + " missing, level has no collision"); return false; }
            using (var r = new BinaryReader(File.OpenRead(path)))
            {
                if (new string(r.ReadChars(4)) != "UFNC" || r.ReadInt32() != 1) { Mod.Log("FreeWalk: bad UFN-collision.bin"); return false; }
                int vc = r.ReadInt32(), ic = r.ReadInt32();
                var verts = new Vector3[vc];
                for (int i = 0; i < vc; i++) verts[i] = new Vector3(r.ReadSingle(), r.ReadSingle(), r.ReadSingle());
                var idx = new int[ic];
                for (int i = 0; i < ic; i++) idx[i] = r.ReadInt32();
                _mesh = new Mesh { name = "UFNMod.WorldCollision", indexFormat = IndexFormat.UInt32 };
                _mesh.vertices = verts;
                _mesh.triangles = idx;
                _mesh.RecalculateBounds();
                Mod.Log("FreeWalk: collision mesh loaded, " + vc + " vertices, " + ic / 3 + " triangles");
            }
            return true;
        }
    }
}
