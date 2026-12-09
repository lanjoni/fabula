(import planar :as planar)
(import fbl/draw :as fbl.draw)
(import fbl/ent :as fbl.ent)
(import fbl/render :as fbl.render)

(def- body-base-offset -0.72)
(def- head-offset 0.42)

(defn load!
  "Create the two meshes shared by the enemy robots."
  []
  {:body (fbl.render/gen-mesh! {:kind :cylinder :size [0.39 1 12]} [0.45 0.24 0.66])
   :head (fbl.render/gen-mesh! {:kind :sphere :size [0.30 8 12]} [0.63 0.48 0.83])})

(defn- part-position [pos offset]
  (planar/at-height pos (+ (pos 1) offset)))

(defn create!
  "Attach mesh entities at the collider's spawn position."
  [meshes pos]
  {:body (fbl.ent/new! :robot-arena {:mesh (meshes :body) :pos (part-position pos body-base-offset)})
   :head (fbl.ent/new! :robot-arena {:mesh (meshes :head) :pos (part-position pos head-offset)})})

(defn destroy!
  "Release an enemy's mesh entities."
  [visual]
  (fbl.ent/destroy! (visual :head))
  (fbl.ent/destroy! (visual :body)))

(defn- status-color [data]
  (cond
    (zero? (data :health)) [72 88 97]
    (pos? (data :stun)) [255 225 165]
    (data :windup) [255 180 64]
    (= (data :health) 1) [239 106 79]
    [116 232 249]))

(defn update!
  "Follow the collider and point the status light toward the player."
  [visual pos target data]
  (let [head (part-position pos head-offset)
        [x z] (planar/direction pos target)]
    (fbl.ent/set-pos! (visual :body) (part-position pos body-base-offset))
    (fbl.ent/set-pos! (visual :head) head)
    (fbl.draw/sphere! [(+ (head 0) (* 0.27 x)) (head 1) (+ (head 2) (* 0.27 z))]
                      0.12 (status-color data))))
