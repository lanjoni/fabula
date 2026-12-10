(import fbl/draw :as fbl.draw)
(import fbl/nav :as fbl.nav)
(import fbl/phys :as fbl.phys)

(def- collider-color [80 195 238 255])
(def- exit-color [104 234 153 255])
(def- path-color [255 221 111 255])
(def- patrol-color [255 111 132 255])

(defn toggle! [state]
  (put state :debug (not (state :debug)))
  (put state :debug-path nil)
  (put state :debug-refresh 0))

(defn- raised [[x y z]]
  [x (+ y 0.06) z])

(defn- route! [points start color]
  (for i (+ start 1) (length points)
    (fbl.draw/line! (raised (points (- i 1))) (raised (points i)) color)))

(defn- refresh-path! [state pos dt]
  (update state :debug-refresh |(- $ dt))
  (when (<= (state :debug-refresh) 0)
    (when-let [exit (find |(= "level-end" ($ :type)) (state :areas))]
      (let [[x y z] (exit :pos)]
        (put state :debug-path (fbl.nav/find-path pos [x (- y ((exit :half-size) 1)) z]))))
    (put state :debug-refresh 0.25)))

(defn draw! [state pos dt]
  (refresh-path! state pos dt)
  (each body (state :bodies)
    (let [shape (body :shape)]
      (when (= :box (shape :kind))
        (fbl.draw/cube-wires! (body :pos) (map |(+ $ 0.015) (shape :size))
                             collider-color (body :rot)))))
  (each area (state :areas)
    (fbl.draw/cube-wires! (area :pos) (area :half-size) exit-color))
  (when-let [path (state :debug-path)]
    (route! path 0 path-color))
  (each enemy (state :enemies)
    (each point (enemy :patrol)
      (fbl.draw/sphere-wires! (raised point) 0.15 patrol-color))
    (when-let [path (enemy :path)]
      (route! path (max 0 (- (enemy :corner) 1)) patrol-color)))
  (let [[x y z] pos]
    (when-let [hit (fbl.phys/raycast pos [x (- y 3) z])]
      (fbl.draw/line! (hit :pos) (map + (hit :pos) (hit :normal)) collider-color)
      (fbl.draw/sphere-wires! (raised (hit :pos)) 0.15 collider-color)))
  (fbl.draw/text! (string "Debug   Shadow caster: " (or (get (state :shadow-light) :name) "none"))
                  20 110 17 [231 238 244 255])
  (fbl.draw/text! "Colliders" 20 136 16 collider-color)
  (fbl.draw/text! "Triggers" 112 136 16 exit-color)
  (fbl.draw/text! "Path to exit" 202 136 16 path-color)
  (fbl.draw/text! "Patrol paths" 325 136 16 patrol-color))
