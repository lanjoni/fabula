(import combat :as combat)
(import planar :as planar)
(import fbl/draw :as fbl.draw)
(import fbl/ent :as fbl.ent)
(import ui :as ui)

(def- path-color [115 237 232])
(def- facing-color [255 230 122])
(def- hit-color [147 241 183])
(def- blocked-color [255 110 110])

(defn- reach-point [[x y z] yaw reach]
  [(+ x (* reach (math/sin yaw))) y (+ z (* reach (math/cos yaw)))])

(defn- draw-reach! [pos yaw reach]
  (let [half-angle (math/acos combat/punch-alignment)
        left (- yaw half-angle)
        right (+ yaw half-angle)
        step (/ (* 2 half-angle) 12)
        lower (planar/at-height pos (- (pos 1) combat/punch-half-height))
        upper (planar/at-height pos (+ (pos 1) combat/punch-half-height))]
    (each height [lower upper]
      (var previous height)
      (for index 0 13
        (let [point (reach-point height (+ left (* step index)) reach)]
          (fbl.draw/line! previous point facing-color)
          (set previous point)))
      (fbl.draw/line! previous height facing-color))
    (each angle [left yaw right]
      (fbl.draw/line! (reach-point lower angle reach) (reach-point upper angle reach) facing-color))))

(defn- draw-punch-ray! [ray]
  (let [color (if (ray :hit) hit-color blocked-color)
        from (ray :from)
        to (ray :to)
        height (+ (from 1) combat/punch-half-height)
        marker (planar/at-height to height)]
    (fbl.draw/line! from to color)
    (fbl.draw/line! (planar/at-height from height) marker color)
    (fbl.draw/line! to marker color)
    (fbl.draw/sphere-wires! marker 0.13 color)))

(defn- draw-route! [enemy]
  (let [data (fbl.ent/data enemy)]
    (when-let [path (data :path)]
      (var previous (planar/at-height (fbl.ent/get-pos enemy) 0.06))
      (for index (data :corner) (length path)
        (let [point (planar/at-height (path index) 0.06)]
          (fbl.draw/line! previous point path-color)
          (set previous point))))))

(defn draw!
  "Draw routes, punch reach, and the rays cast during the swing."
  [state config]
  (let [player (state :player)
        data (fbl.ent/data player)
        [forward-x forward-z] (data :facing)]
    (draw-reach! (fbl.ent/get-pos player) (math/atan2 forward-x forward-z) (config :punch-reach))
    (when (and (= (data :clip) :punch) (data :hit))
      (each ray (or (data :punch-rays) [])
        (draw-punch-ray! ray)))
    (each enemy (state :enemies)
      (draw-route! enemy))
    (ui/draw-text! "Debug   Cyan routes   Yellow punch reach   Green hit   Red blocked ray"
                   20 560 16 path-color)))
