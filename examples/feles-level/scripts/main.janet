(import level :as level)
(import debug :as debug)
(import fbl/camera :as fbl.camera)
(import fbl/draw :as fbl.draw)
(import fbl/ent :as fbl.ent)
(import fbl/input :as fbl.input)
(import fbl/keys :as fbl.keys)
(import fbl/nav :as fbl.nav)
(import fbl/phys :as fbl.phys)
(import fbl/scene :as fbl.scene)

(def level-state @{})
(def level-path "examples/feles-level/assets/level1.glb")

(defn- move! [id dx dz speed]
  (let [distance (max 0.001 (math/sqrt (+ (* dx dx) (* dz dz))))
        vy ((fbl.phys/character-velocity id) 1)]
    (fbl.phys/character-set-velocity! id [(/ (* dx speed) distance) vy (/ (* dz speed) distance)])))

(defn- update-player! [id]
  (let [dx (- (if (fbl.input/pressed? :left) 1 0) (if (fbl.input/pressed? :right) 1 0))
        dz (- (if (fbl.input/pressed? :up) 1 0) (if (fbl.input/pressed? :down) 1 0))
        speed (if (fbl.input/pressed? :run) 10 6)]
    (move! id dx dz speed)))

(defn- update-patrol! [enemy pos dt]
  (let [id (enemy :id)
        patrol (enemy :patrol)]
    (when (and (not (empty? patrol)) (fbl.phys/character-on-ground? id))
      (when (<= (enemy :retry) 0)
        (when (not (enemy :path))
          (let [path (fbl.nav/find-path pos (patrol (enemy :target)))]
            (put enemy :path path)
            (put enemy :corner 0)
            (when (not path) (put enemy :retry 1)))))
      (when (> (enemy :retry) 0) (update enemy :retry |(- $ dt)))
      (if-let [corner (get (enemy :path) (enemy :corner))]
        (let [dx (- (corner 0) (pos 0))
              dz (- (corner 2) (pos 2))]
          (if (< (+ (* dx dx) (* dz dz)) 0.16)
            (do (update enemy :corner inc) (move! id 0 0 0))
            (move! id dx dz (enemy :speed))))
        (do
          (when (enemy :path)
            (put enemy :path nil)
            (update enemy :target |(mod (inc $) (length patrol))))
          (move! id 0 0 0))))))

(defn- overlaps? [pos center half-size]
  (let [[x y z] (map - pos center)
        [hx hy hz] half-size
        dx (max 0 (- (math/abs x) hx))
        dy (max 0 (- (math/abs y) hy level/half-height))
        dz (max 0 (- (math/abs z) hz))]
    (<= (+ (* dx dx) (* dy dy) (* dz dz)) (* level/radius level/radius))))

(defn- update-markers! [state pos]
  (each score (state :scores)
    (when (and (not (score :collected)) (overlaps? pos (score :pos) [0.35 0.35 0.35]))
      (fbl.ent/destroy! (score :view))
      (put score :collected true)
      (update state :collected inc)))
  (each area (state :areas)
    (let [inside (overlaps? pos (area :pos) (area :half-size))]
      (when (and inside (not (area :inside)) (= "level-end" (area :type)))
        (let [message (if (> (state :collected) 0) "Level change: level-1 -> level-2"
                        "Collect a score before exiting.")]
          (put state :message message)
          (print message)))
      (when (and (not inside) (area :inside)) (put state :message nil))
      (put area :inside inside))))

(defn- update-level! [frame]
  (when-let [player (level-state :player)]
    (let [pos (fbl.ent/get-pos player)]
      (update-player! player)
      (update-markers! level-state pos)
      (level/update-shadow! level-state pos)
      (when (fbl.input/just-pressed? :enemy-lights) (level/toggle-enemy-lights! level-state))
      (each enemy (level-state :enemies)
        (let [enemy-pos (fbl.ent/get-pos (enemy :id))]
          (update-patrol! enemy enemy-pos (frame :delta))
          (when (level-state :enemy-lights)
            (level/update-enemy-light! enemy enemy-pos (frame :delta)))))
      (when (fbl.input/just-pressed? :debug) (debug/toggle! level-state))
      (when (level-state :debug) (debug/draw! level-state pos (frame :delta))))
    (fbl.draw/text! (string "Level 1   Scores " (level-state :collected) "/" (length (level-state :scores)))
                    20 18 22 [231 238 244 255])
    (fbl.draw/text! (if (level-state :enemy-lights)
                     "WASD / arrows   Shift to run   B for debug   L: enemy lights on"
                     "WASD / arrows   Shift to run   B for debug   L: enemy lights off")
                    20 48 16 [185 199 213 255])
    (when-let [message (level-state :message)]
      (fbl.draw/text! message 20 76 20 [252 198 73 255]))))

(fbl.input/configure!
  {:key->action {fbl.keys/w :up fbl.keys/up :up fbl.keys/s :down fbl.keys/down :down
                 fbl.keys/a :left fbl.keys/left :left fbl.keys/d :right fbl.keys/right :right
                 fbl.keys/left-shift :run fbl.keys/right-shift :run
                 fbl.keys/b :debug fbl.keys/l :enemy-lights}})

(fbl.scene/register!
  {:level-1 {:create (fn []
                      (level/load! level-state level-path)
                      (fbl.camera/set-mode! :follow
                        {:target (level-state :player) :offset [0 17 -12] :lerp 10}))
             :update update-level!
             :destroy (fn [] (level/unload! level-state))}}
  {:start-only [:level-1]})
