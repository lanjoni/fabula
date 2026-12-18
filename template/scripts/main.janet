# The game's main script: the engine evaluates it at boot. Scenes
# register here; everything else lives in scripts/ as imports under
# the same root.

(import fbl/scene :as fbl.scene)
(import fbl/draw :as fbl.draw)
(import fbl/ent :as fbl.ent)
(import fbl/render :as fbl.render)

(defn- quat-from-spin
  "A quaternion rotating around the world Y axis by `angle` radians."
  [angle]
  (let [half (/ angle 2)]
    [(math/sin half) 0 0 (math/cos half)]))

(var cube nil)
(var spin 0)

(fbl.scene/register!
  {:world {:create (fn []
                     (set cube (fbl.ent/new! :world
                                             {:mesh (fbl.render/gen-mesh! {:kind :cube :size [1 1 1]
                                                                           :texture "assets/cube.png"})
                                              :pos [0 0 0]})))
           :update (fn [frame]
                     (set spin (+ spin (* 0.7 (frame :delta))))
                     (fbl.ent/set-rot! cube (quat-from-spin spin))
                     (fbl.draw/text! "my fabula game" 20 20 24 [255 255 255]))}})

# Deferred: the scene boots at the end of the first frame.
(fbl.scene/switch! :world)
