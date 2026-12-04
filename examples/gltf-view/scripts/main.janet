# gltf-view (Phase 4 session 3): loads the Crocotile glTF fixture as a
# mesh asset, spawns it as a level entity, and the harness auto-draws
# and auto-frames it. The node data path (names + Crocotile extras) is
# proven in the HUD: this is the adapter surface Phase 5's level
# importer will build on (docs/protocol.md fbl.render/gltf-nodes).
(import fbl/scene :as fbl.scene)
(import fbl/render :as fbl.render)
(import fbl/ent :as fbl.ent)
(import fbl/draw :as fbl.draw)

# Native runs use the repo asset path; the wasm bundle preloads the
# fixture at the FS root. First path that loads wins.
(def fixture-paths
  ["assets/test/croctile/waterfallGuide18.gltf"
   "waterfallGuide18.gltf"])

(defn load-fixture []
  (var found nil)
  (each p fixture-paths
    (when (nil? found)
      # Fiber probe: a failed load yields a non-dead fiber; no protect
      # shape guessing.
      (def f (fiber/new (fn [] (fbl.render/load-gltf p)) :ti))
      (def res (resume f))
      (when (= (fiber/status f) :dead) (set found res))))
  (or found (error "load-gltf: waterfall fixture not found")))

(var fixture nil)
(var level-id nil)
(var node-count 0)
(var named-count 0)
(var extras-count 0)

(fbl.scene/register!
  {:world
   {:create
    (fn []
      (set fixture (load-fixture))
      (def nodes (fbl.render/gltf-nodes fixture))
      (set node-count (length nodes))
      (each n nodes
        (when (n :name) (set named-count (+ named-count 1)))
        (when (n :extras) (set extras-count (+ extras-count 1))))
      (set level-id (fbl.ent/new! :level {:mesh fixture})))
    :update
    (fn [_]
      (def stats (fbl.render/stats))
      (fbl.draw/text! "fabula gltf-view: drag orbit, wheel zoom" 10 10 18 [26 74 41])
      (fbl.draw/text! (string "glTF nodes " node-count
                              "  named " named-count
                              "  extras " extras-count)
                      10 34 16 [30 60 40])
      (fbl.draw/text! (string "stats " (stats :fps) " fps, "
                              (stats :draw-calls) " draws, "
                              (stats :meshes) " meshes")
                      10 56 16 [30 60 40]))}})

(fbl.scene/switch! :world)
