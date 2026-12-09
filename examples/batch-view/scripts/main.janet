# batch-view as a pure Janet script over the shared host
# harness. Static geometry batching: the
# Crocotile fixture laid out as a 4x4 instance grid (528 objects) and
# fbl.render/bake!d into batched meshes — one mesh per material, so the
# level draws in a handful of calls. The script owns layout, lights and
# HUD; the harness draws the baked :mesh entity.
#
# The old Zig demo's knobs carry over: FABULA_LIGHTS=<0..4> animates
# that many orbiting point lights (host cfg datum, batchview/lights),
# FABULA_UNLIT=1 is the harness lit/unlit A/B.
(import fbl/scene :as fbl.scene)
(import fbl/render :as fbl.render)
(import fbl/ent :as fbl.ent)
(import fbl/draw :as fbl.draw)
(import fbl/camera :as fbl.camera)

(def grid-side 4)

(defn load-fixture []
  (var found nil)
  (each p ["assets/test/croctile/waterfallGuide18.gltf" "/waterfallGuide18.gltf"]
    (when (nil? found)
      (let [f (fiber/new (fn [] (fbl.render/load-gltf p)) :ti)
            res (resume f)]
        (when (= (fiber/status f) :dead) (set found res)))))
  (or found (error "batch-view: cannot load the Crocotile fixture")))

(defn spread3 [b]
  (max (- ((b :max) 0) ((b :min) 0))
       (- ((b :max) 1) ((b :min) 1))
       (- ((b :max) 2) ((b :min) 2))))

(var fixture nil)
(var baked nil)
(var node-count 0)
(var spacing 0)
(var light-ids @[])
(var light-t 0)
(var light-count 0)

(fbl.scene/register!
  {:world
   {:create
    (fn []
      (set fixture (load-fixture))
      (set node-count (length (fbl.render/gltf-nodes fixture)))
      (let [b (fbl.render/mesh-bounds fixture)
            size (spread3 b)
            entries @[]]
        (set spacing (* 1.2 size))
        # The instance grid: grid-side^2 placements of EVERY fixture
        # mesh, offset to the cell center. bake! merges per material and
        # splits groups past the u16 index space, so the batch count is
        # however many meshes the level needs, not objects.
        (each ig (range (* grid-side grid-side))
          # Janet division is exact: integer rows need math/floor.
          (let [gx (mod ig grid-side)
                gz (math/floor (/ ig grid-side))
                ox (* (- gx (/ (- grid-side 1) 2)) spacing)
                oz (* (- gz (/ (- grid-side 1) 2)) spacing)]
            (array/push entries {:mesh fixture :pos [ox 0 oz]})))
        (set baked (fbl.render/bake! entries))
        (fbl.ent/new! :level {:mesh baked :pos [0 0 0]})
        (fbl.camera/set-mode! :orbit
                              {:center [0 (/ spacing 4) 0]
                               :distance (* 2.1 spacing grid-side)})
        # The old demo's default tone, expressed through the light cfuns
        # (viewers' tuned ambient; one directional, no shadow caster —
        # that proof belongs to the shadow demos).
        (fbl.render/set-ambient! [0.58 0.59 0.61])
        (fbl.render/light-add! {:kind :directional
                                :dir [0.28 0.55 0.9]
                                :color [0.9 0.88 0.84]})
        (set light-count (batchview/lights))
        (loop [i :range [0 light-count]]
          (array/push light-ids
                      (fbl.render/light-add! {:kind :point
                                              :color [1 0.8 0.4]
                                              :intensity 2.5
                                              :range (* spacing 2)})))))
    :update
    (fn [i]
      # Script-driven point lights orbit the level (FABULA_LIGHTS>0).
      (when (> light-count 0)
        (set light-t (+ light-t (* (i :delta) 0.9)))
        (let [radius (* spacing 1.5)]
          (loop [li :range [0 light-count]]
            (let [a (+ light-t (* li (/ (* 2 math/pi) light-count)))
                  px (* radius (math/cos (/ a light-count)))
                  pz (* radius (math/sin (/ a light-count)))]
              (fbl.render/light-set! (get light-ids li)
                                     {:pos [px (* spacing 0.9) pz]})))))
      (fbl.draw/grid! 20 spacing)
      # Script-owned HUD: the batching acceptance numbers, live.
      (let [stats (fbl.render/stats)]
        (fbl.draw/text!
          (string (* node-count (* grid-side grid-side))
                  " objects -> " (stats :draw-calls) " draw calls")
          10 10 18 [35 120 35])
        (fbl.draw/text!
          "fabula batch-view: fbl.render/bake! (static geometry batching)"
          10 34 18 [35 120 35])
        (fbl.draw/text! (string "FPS " (stats :fps)) 10 58 18 [35 120 35])))}})
(fbl.scene/switch! :world)
