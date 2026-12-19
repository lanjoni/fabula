(import fbl/camera :as fbl.camera)
(import fbl/draw :as fbl.draw)
(import fbl/ent :as fbl.ent)
(import fbl/input :as fbl.input)
(import fbl/keys :as fbl.keys)
(import fbl/render :as fbl.render)
(import fbl/scene :as fbl.scene)

(def asset-dir "examples/first-person-maze/assets/")
(def map-position [-16 0 -8])
(def start-position [0.2 0.4 0.2])
(def start-yaw -3.066733)
(def radius 0.1)
(def speed 5.4)
(def map-scale 4)

(var maze nil)
(var wall-runs nil)
(var position start-position)
(var yaw start-yaw)
(var pitch 0)
(var roll 0)

(defn clamp [value low high]
  (min high (max low value)))

(defn wall? [x z]
  (let [width (maze :width)
        height (maze :height)]
    (or (< x 0) (>= x width) (< z 0) (>= z height)
        (= 1 (get (maze :cells) (+ x (* z width)))))))

(defn cell [value]
  (math/floor (+ value 0.5)))

(defn blocked? [world-x world-z]
  (let [x (- world-x (map-position 0))
        z (- world-z (map-position 2))]
    (var hit false)
    (for row (cell (- z radius)) (+ 1 (cell (+ z radius)))
      (for col (cell (- x radius)) (+ 1 (cell (+ x radius)))
        (when (wall? col row)
          (let [dx (- x (clamp x (- col 0.5) (+ col 0.5)))
                dz (- z (clamp z (- row 0.5) (+ row 0.5)))]
            (when (<= (+ (* dx dx) (* dz dz)) (* radius radius))
              (set hit true))))))
    hit))

(defn minimap-runs []
  (def runs @[])
  (for z 0 (maze :height)
    (var x 0)
    (while (< x (maze :width))
      (if (wall? x z)
        (let [first x]
          (while (and (< x (maze :width)) (wall? x z)) (++ x))
          (array/push runs [(* first map-scale) (* z map-scale) (* (- x first) map-scale)]))
        (++ x))))
  runs)

(defn action-axis [positive negative]
  (- (if (fbl.input/pressed? positive) 1 0)
     (if (fbl.input/pressed? negative) 1 0)))

(defn stick [action]
  (let [value (fbl.input/axis action)]
    (if (< (math/abs value) 0.25) 0 value)))

(defn move! [dt]
  (let [forward (- (action-axis :forward :back) (stick :move-y))
        right (+ (action-axis :right :left) (stick :move-x))
        stride (/ (* speed dt) (max 1 (math/sqrt (+ (* forward forward) (* right right)))))
        sin-yaw (math/sin yaw)
        cos-yaw (math/cos yaw)
        [x y z] position
        next-x (+ x (* stride (- (* forward sin-yaw) (* right cos-yaw))))
        next-z (+ z (* stride (+ (* forward cos-yaw) (* right sin-yaw))))
        safe-x (if (blocked? next-x z) x next-x)
        safe-z (if (blocked? safe-x next-z) z next-z)]
    (set position [safe-x y safe-z])))

(defn draw-hud! []
  (let [[viewport-width] ((fbl.render/settings) :viewport)
        width (* map-scale (maze :width))
        height (* map-scale (maze :height))
        x (- viewport-width width 20)
        y 20
        col (cell (- (position 0) (map-position 0)))
        row (cell (- (position 2) (map-position 2)))]
    (fbl.draw/rectangle! [x y width height] [0 0 0])
    (each [dx dy length] wall-runs
      (fbl.draw/rectangle! [(+ x dx) (+ y dy) length map-scale] [255 255 255]))
    (fbl.draw/rectangle-wires! [x y width height] [0 228 48])
    (fbl.draw/rectangle! [(+ x (* col map-scale)) (+ y (* row map-scale)) map-scale map-scale] [230 41 55])
    (fbl.draw/text! (string ((fbl.render/stats) :fps) " FPS") 10 10 20 [0 117 44])
    (when (not (fbl.input/pointer-captured?))
      (fbl.draw/rectangle! [10 38 210 28] [245 245 245])
      (fbl.draw/text! "Click for mouse look" 18 44 18 [30 30 30]))))

(defn create! []
  (set maze (fbl.render/load-cubicmap! (string asset-dir "cubicmap.png")
                                     (string asset-dir "cubicmap_atlas.png") [1 1 1]))
  (fbl.ent/new! :maze {:mesh (maze :mesh) :pos map-position})
  (set wall-runs (minimap-runs))
  (set position start-position)
  (set yaw start-yaw)
  (set pitch 0)
  (set roll 0)
  (fbl.input/configure!
    {:key->action {fbl.keys/w :forward fbl.keys/s :back fbl.keys/a :left fbl.keys/d :right
                   fbl.keys/right :look-right fbl.keys/left :look-left
                   fbl.keys/down :look-down fbl.keys/up :look-up
                   fbl.keys/q :roll-left fbl.keys/e :roll-right}
     :button->action {271 :level-view}
     :axis-index->action {0 :move-x 1 :move-y 2 :look-x 3 :look-y}})
  (fbl.camera/set-mode! :first-person {:pos position :yaw yaw :pitch pitch :roll roll :fov 45})
  (fbl.input/set-pointer-capture! true))

(defn update! [{:delta delta}]
  (let [dt (min delta 0.1)
        [dx dy] (if (fbl.input/pointer-captured?) (fbl.input/pointer-delta) [0 0])
        turn (* 1.8 dt (+ (action-axis :look-right :look-left) (stick :look-x)))
        tilt (* 1.8 dt (- (action-axis :look-up :look-down) (stick :look-y)))]
    (set yaw (- yaw turn (* 0.003 dx)))
    (set pitch (clamp (+ pitch tilt (* -0.003 dy)) -1.5 1.5))
    (set roll (+ roll (* 1.8 dt (action-axis :roll-left :roll-right))))
    (when (fbl.input/just-pressed? :level-view)
      (set pitch 0)
      (set roll 0))
    (move! dt)
    (fbl.camera/update! {:pos position :yaw yaw :pitch pitch :roll roll})
    (draw-hud!)))

(defn destroy! []
  (fbl.input/set-pointer-capture! false)
  (fbl.ent/remove-by-origin! :maze)
  (set maze nil)
  (set wall-runs nil))

(fbl.scene/register! {:maze {:create create! :update update! :destroy destroy!}}
                    {:start-only [:maze]})
