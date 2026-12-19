(import combat :as combat)
(import entities/enemy/steering :as steering)
(import entities/enemy/visual :as visual)
(import fbl/ent :as fbl.ent)
(import fbl/phys :as fbl.phys)

(def radius 0.42)
(def- half-height 0.32)

(defn create!
  "Spawn an enemy's collider and robot mesh at a marked point."
  [meshes [x _ z]]
  (let [pos [x (+ half-height radius) z]
        id (fbl.phys/body-add!
             {:origin :robot-arena :shape {:kind :capsule :size [half-height radius]}
              :pos pos
              :mass 7 :friction 0 :restitution 0 :angular-damping 40})
        data (fbl.ent/data id)]
    (put data :visual (visual/create! meshes id))
    (merge-into data
                {:health 2
                 :stun 0
                 :flash 0
                 :flash-shown false
                 :cooldown 0
                 :route-delay 0})
    id))

(defn- defeated? [data]
  (and (zero? (data :health)) (zero? (data :stun))))

(defn- step-enemy! [state enemy target dt config]
  (let [data (fbl.ent/data enemy)
        pos (fbl.ent/get-pos enemy)
        active (and (state :started) (nil? (state :result)))]
    (update data :stun |(max 0 (- $ dt)))
    (update data :flash |(max 0 (- $ dt)))
    (when (zero? (data :stun))
      (let [[x z] (if (and active (> (data :health) 0))
                    (do
                      (update data :cooldown |(max 0 (- $ dt)))
                      (update data :route-delay - dt)
                      (cond
                        (data :windup)
                        (do
                          (update data :windup - dt)
                          (when (<= (data :windup) 0)
                            (put data :windup nil)
                            (put data :cooldown 0.85)
                            (when (combat/can-strike? enemy pos target)
                              (combat/damage-player! state)))
                          [0 0])
                        (combat/can-strike? enemy pos target)
                        (do
                          (when (zero? (data :cooldown))
                            (put data :windup 0.40))
                          [0 0])
                        (do
                          (when (<= (data :route-delay) 0)
                            (steering/route! data pos target))
                          (steering/steer state enemy pos
                                          (steering/chase-direction! data pos target)))))
                    [0 0])
            speed (config :agent-speed)]
        (fbl.phys/set-velocity! enemy [(* x speed) 0 (* z speed)])))
    (when (not (defeated? data))
      (visual/update! enemy pos target data))))

(defn update!
  "Advance, draw, and remove enemies for the current frame."
  [state target dt config]
  (let [enemies (state :enemies)]
    (each enemy enemies
      (step-enemy! state enemy target dt config))
    (var index (- (length enemies) 1))
    (while (>= index 0)
      (let [enemy (enemies index)
            data (fbl.ent/data enemy)]
        (when (defeated? data)
          (visual/destroy! (data :visual))
          (fbl.ent/destroy! enemy)
          (array/remove enemies index)))
      (-- index))))
