(import fbl/camera :as fbl.camera)
(import fbl/draw :as fbl.draw)
(import fbl/ent :as fbl.ent)
(import fbl/input :as fbl.input)
(import fbl/render :as fbl.render)
(import fbl/scene :as fbl.scene)

(def asset-dir "examples/ui-demo/assets/")
(def sprite-delay 0.35)
(def max-input 28)
(def palette
  {:panel [16 24 34 220]
   :border [86 120 150]
   :ink [235 241 245]
   :muted [170 190 205]
   :warm [255 196 120]
   :cool [130 220 255]})

(var font nil)
(var sprites nil)
(var cube nil)
(var crate nil)
(var typed "")
(var submitted "")
(var sprite-time 0)
(var sprite-frame 0)

(fbl.input/configure!
  {:key->action {259 :backspace
                 257 :submit}})

(defn drop-last-char [s]
  (if (= 0 (length s))
    s
    (let [bytes (string/bytes s)]
      (var end (- (length s) 1))
      (while (and (> end 0) (= 0x80 (band (get bytes end) 0xc0)))
        (set end (- end 1)))
      (string/slice s 0 end))))

(defn update-text! []
  (let [chars (fbl.input/chars)]
    (when (> (length chars) 0)
      (when (< (length typed) max-input)
        (set typed (string typed chars)))))
  (when (fbl.input/just-pressed? :backspace)
    (set typed (drop-last-char typed)))
  (when (fbl.input/just-pressed? :submit)
    (set submitted typed)))

(defn draw-shapes! []
  (fbl.draw/rectangle! [30 300 420 74] [22 34 48])
  (fbl.draw/rectangle-wires! [30 300 420 74] (palette :border))
  (fbl.draw/circle! [72 337] 22 (palette :warm))
  (fbl.draw/circle-wires! [72 337] 28 (palette :ink))
  (fbl.draw/ellipse! [140 337] [34 18] (palette :cool))
  (fbl.draw/ellipse-wires! [140 337] [40 24] (palette :ink))
  (fbl.draw/triangle! [206 360] [230 310] [254 360] [255 120 110])
  (fbl.draw/triangle-wires! [206 360] [230 310] [254 360] (palette :ink))
  (fbl.draw/polygon! [[296 312] [330 322] [338 352] [310 362] [282 344]] [140 220 150])
  (fbl.draw/polygon-wires! [[296 312] [330 322] [338 352] [310 362] [282 344]] (palette :ink))
  (fbl.draw/line-2d! [368 315] [430 362] (palette :warm) 3)
  (fbl.draw/line-2d! [368 362] [430 315] (palette :cool) 3))

(defn draw-text-samples! []
  (let [measure (fbl.draw/text-size "measured box" 16 {:font font})
        box-w (+ (measure :width) 20)
        box-h (+ (measure :height) 12)]
    (fbl.draw/rectangle! [30 390 box-w box-h] [32 52 70])
    (fbl.draw/rectangle-wires! [30 390 box-w box-h] (palette :cool))
    (fbl.draw/text! "measured box" 40 396 16 (palette :ink) {:font font}))
  (fbl.draw/text! "Fabula UI Demo"
                  30 26 30 (palette :ink)
                  {:font font})
  (fbl.draw/text! "A wrapped paragraph aligned left with a TTF font, sized by the engine and drawn as one overlay item."
                  30 70 16 (palette :muted)
                  {:font font :width 330 :line-height 1.35})
  (fbl.draw/text! "centered"
                  250 162 16 (palette :warm)
                  {:font font :align :center})
  (fbl.draw/text! "right"
                  250 186 16 (palette :cool)
                  {:font font :align :right}))

(defn draw-sprites! []
  (fbl.draw/texture! sprites [30 470]
                     {:size [128 64]
                      :rotation -8
                      :origin [64 32]
                      :color [255 255 255 235]})
  (fbl.draw/text! "texture!" 176 492 16 (palette :muted) {:font font})
  (fbl.draw/sprite! sprites sprite-frame [32 32] [176 520]
                    {:scale 2 :origin [32 32] :rotation 0})
  (fbl.draw/text! "sprite!" 280 532 16 (palette :muted) {:font font}))

(defn draw-input! []
  (fbl.draw/rectangle! [30 600 420 44] [10 16 24])
  (fbl.draw/rectangle-wires! [30 600 420 44] (palette :warm))
  (fbl.draw/text! (string "Name: " typed "_")
                  42 612 18 (palette :ink)
                  {:font font})
  (fbl.draw/text! (string "submitted: " (if (= "" submitted) "-" submitted))
                  30 656 16 (palette :muted)
                  {:font font})
  (fbl.draw/text! "Type to edit. Backspace deletes. Enter submits."
                  30 682 14 (palette :muted)
                  {:font font}))

(defn draw-world-marker! []
  (when (fbl.camera/world-to-screen [0 2.1 0])
    (let [projected (fbl.camera/world-to-screen [0 2.1 0])
          x ((projected :pos) 0)
          y ((projected :pos) 1)]
      (fbl.draw/line-2d! [x y] [x (- y 34)] (palette :warm) 2)
      (fbl.draw/line-2d! [x (- y 34)] [(- x 28) (- y 34)] (palette :warm) 1)
      (fbl.draw/triangle! [x (- y 44)] [(- x 8) (- y 32)] [(+ x 8) (- y 32)] (palette :warm))
      (fbl.draw/text! "crate"
                      (+ x 34) (- y 40) 16 (palette :warm)
                      {:font font :align :left}))))

(defn create! []
  (set font (fbl.render/load-font! (string asset-dir "ui-font.ttf") 36))
  (set sprites (fbl.render/load-texture! (string asset-dir "sprites.png")))
  (set cube (fbl.render/gen-mesh! {:kind :cube :size [1.4 1.4 1.4]} [255 214 140]))
  (set crate (fbl.ent/new! :ui-demo {:mesh cube :pos [0 1 0]}))
  (fbl.camera/set-mode! :orbit {:center [0 1 0] :distance 9 :yaw 0.65 :pitch 0.4}))

(defn update! [frame]
  (let [dt (frame :delta)]
    (update-text!)
    (set sprite-time (+ sprite-time dt))
    (when (>= sprite-time sprite-delay)
      (set sprite-time 0)
      (set sprite-frame (if (= sprite-frame 0) 1 0)))
    (fbl.draw/grid! 12 1)
    (fbl.draw/plane! [0 0 0] [5 5] [24 34 46])
    (draw-world-marker!)
    (fbl.draw/rectangle! [16 16 452 256] (palette :panel))
    (fbl.draw/rectangle-wires! [16 16 452 256] (palette :border))
    (draw-text-samples!)
    (draw-shapes!)
    (fbl.draw/spline! [[30 452] [110 430] [190 460] [270 428] [350 452] [430 434]]
                      (palette :cool)
                      {:kind :catmull-rom :thickness 3})
    (draw-sprites!)
    (draw-input!)))

(defn destroy! []
  (when crate (fbl.ent/remove-by-origin! :ui-demo))
  (when font (fbl.render/unload-font! font))
  (when sprites (fbl.render/unload-texture! sprites))
  (set font nil)
  (set sprites nil)
  (set cube nil)
  (set crate nil)
  (set typed "")
  (set submitted ""))

(fbl.scene/register! {:demo {:create create! :update update! :destroy destroy!}}
                    {:start-only [:demo]})
