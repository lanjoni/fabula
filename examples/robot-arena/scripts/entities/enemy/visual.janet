(import planar :as planar)
(import fbl/draw :as fbl.draw)
(import fbl/ent :as fbl.ent)
(import fbl/render :as fbl.render)

(def- body-base-offset -0.72)
(def- head-offset 0.42)
(def- flash-tint [1 0.35 0.25])
(def- flash-emissive [0.95 0.10 0.08])

(defn load!
  "Create the two meshes shared by the enemy robots."
  []
  {:body (fbl.render/gen-mesh! {:kind :cylinder :size [0.39 1 12]} [0.45 0.24 0.66])
   :head (fbl.render/gen-mesh! {:kind :sphere :size [0.30 8 12]} [0.63 0.48 0.83])})

(defn create!
  "Attach mesh entities to the collider."
  [meshes id]
  {:body (fbl.ent/new! :robot-arena {:mesh (meshes :body) :position-source id :pos [0 body-base-offset 0]})
   :head (fbl.ent/new! :robot-arena {:mesh (meshes :head) :position-source id :pos [0 head-offset 0]})})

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

(defn- flash-on? [timer]
  (or (> timer 0.20) (and (> timer 0) (<= timer 0.10))))

(defn- apply-flash! [data on?]
  (when (not= (data :flash-shown) on?)
    (let [visual (data :visual)]
      (when visual
        (each entity [(visual :body) (visual :head)]
          (if on?
            (fbl.ent/set-material! entity
                                   {:tint flash-tint
                                    :emissive flash-emissive
                                    :roughness 0.3})
            (fbl.ent/clear-material! entity)))))
    (put data :flash-shown on?)))

(defn update!
  "Point the attached status light toward the player and blink on damage."
  [id pos target data]
  (apply-flash! data (flash-on? (data :flash)))
  (let [[x z] (planar/direction pos target)]
    (fbl.draw/sphere! [(* 0.27 x) head-offset (* 0.27 z)] 0.12 (status-color data) id)))
