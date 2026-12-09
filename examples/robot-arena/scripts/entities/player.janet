(import combat :as combat)
(import entities/player/animation :as animation)
(import planar :as planar)
(import fbl/camera :as fbl.camera)
(import fbl/ent :as fbl.ent)
(import fbl/input :as fbl.input)
(import fbl/phys :as fbl.phys)
(import fbl/render :as fbl.render)

(def max-health 5)
(def- player-half 0.52)
(def- player-radius 0.35)
(def- player-center (+ player-half player-radius))
(def- punch-time 0.84)
(def- punch-contact 0.30)

(defn- aim! [model data pos]
  (let [ray (fbl.camera/screen-ray)
        origin (ray :pos)
        dir (ray :dir)]
    (when (< (dir 1) -0.001)
      (let [dist (/ (- (pos 1) (origin 1)) (dir 1))]
        (when (> dist 0)
          (let [aim [(+ (origin 0) (* dist (dir 0))) (pos 1)
                     (+ (origin 2) (* dist (dir 2)))]
                [x z] (planar/direction pos aim)]
            (when (or (not (zero? x)) (not (zero? z)))
              (let [yaw (math/atan2 x z)]
                (put data :facing [x z])
                (fbl.ent/set-rot! model [0 (math/sin (/ yaw 2)) 0 (math/cos (/ yaw 2))])))))))))

(defn- movement []
  (let [x (- (if (fbl.input/pressed? :right) 1 0) (if (fbl.input/pressed? :left) 1 0))
        z (- (if (fbl.input/pressed? :back) 1 0) (if (fbl.input/pressed? :forward) 1 0))]
    (planar/direction [0 0 0] [x 0 z])))

(defn create!
  "Spawn the player controller and animated robot."
  [state]
  (let [player (fbl.phys/character-new!
                 {:origin :robot-arena :pos [0 player-center 4]
                  :half-height player-half :radius player-radius :max-strength 15})
        data (fbl.ent/data player)
        mesh (fbl.render/load-gltf "assets/examples/robot.glb")
        model (fbl.ent/new! :robot-arena
                            {:mesh mesh :pos [0 0 4] :rot [0 1 0 0] :scale [0.40 0.40 0.40]})]
    (put data :health max-health)
    (put data :grace 0)
    (put data :facing [0 -1])
    (animation/start! data :idle)
    (put state :player player)
    (put state :mesh mesh)
    (put state :model model)))

(defn update!
  "Read player input and update the controller and robot."
  [state dt config]
  (let [player (state :player)
        model (state :model)
        data (fbl.ent/data player)
        pos (fbl.ent/get-pos player)
        [move-x move-z] (movement)
        walking (or (not (zero? move-x)) (not (zero? move-z)))
        grounded (fbl.phys/character-on-ground? player)]
    (var y-speed ((fbl.phys/character-velocity player) 1))
    (update data :grace |(max 0 (- $ dt)))
    (when (and (= (data :clip) :punch) (>= (data :clip-time) punch-time))
      (animation/start! data :idle))
    (when (and (= (data :clip) :damage) (>= (data :clip-time) 0.32))
      (animation/start! data :idle))

    (when (not= (data :clip) :die)
      (aim! model data pos))
    (when (nil? (state :result))
      (when (or walking (fbl.input/just-pressed? :jump) (fbl.input/just-pressed? :punch))
        (put state :started true))
      (when (and (not= (data :clip) :punch) (not= (data :clip) :damage))
        (let [next-clip
              (cond
                (and grounded (fbl.input/just-pressed? :jump)) (do (set y-speed 4.2) :jump)
                (fbl.input/just-pressed? :punch) :punch
                (not grounded) :jump
                walking :walk
                :idle)]
          (when (not= next-clip (data :clip))
            (animation/start! data next-clip)
            (when (= next-clip :punch) (put data :hit false))))))

    (when (and (= (data :clip) :punch) (not (data :hit))
               (>= (+ (data :clip-time) dt) punch-contact))
      (put data :hit true)
      (combat/punch! state pos data config))

    (let [speed (if (or (state :result) (= (data :clip) :damage)) 0
                  (* (config :walk-speed) (if (= (data :clip) :punch) 0.4 1)))]
      (fbl.phys/character-set-velocity! player [(* move-x speed) y-speed (* move-z speed)])
      (fbl.ent/set-pos! model (planar/at-height pos (- (pos 1) player-center)))
      (animation/update! (state :mesh) data dt))))
