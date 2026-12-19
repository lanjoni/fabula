(import fbl/camera :as fbl.camera)
(import fbl/draw :as fbl.draw)
(import fbl/ent :as fbl.ent)
(import fbl/input :as fbl.input)
(import fbl/keys :as fbl.keys)
(import fbl/render :as fbl.render)
(import fbl/scene :as fbl.scene)

(def asset-dir "examples/ui-demo/assets/")
(def font-path "assets/ui/font.ttf")
(def design-width 1100)
(def design-height 720)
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
(var ui-scale 1)
(var ui-off-x 0)
(var ui-off-y 0)
(var render-scale 1)
(var render-locked false)
(var last-viewport nil)

(fbl.input/configure!
  {:key->action {fbl.keys/backspace :backspace
                 fbl.keys/enter :submit
                 fbl.keys/f1 :res-25
                 fbl.keys/f2 :res-50
                 fbl.keys/f3 :res-75
                 fbl.keys/f4 :res-100}})

(defn drop-last-char [s]
  (if (= 0 (length s))
    s
    (let [bytes (string/bytes s)]
      (var end (- (length s) 1))
      (while (and (> end 0) (= 0x80 (band (get bytes end) 0xc0)))
        (set end (- end 1)))
      (string/slice s 0 end))))

(defn update-ui-transform! []
  (let [[vw vh] ((fbl.render/settings) :viewport)
        s (min (/ vw design-width) (/ vh design-height))]
    (set ui-scale s)
    (set ui-off-x (* 0.5 (- vw (* design-width s))))
    (set ui-off-y (* 0.5 (- vh (* design-height s))))))

(defn apply-render-scale! []
  (let [[vw vh] ((fbl.render/settings) :viewport)]
    (fbl.render/set-resolution! [(max 1 (math/round (* vw render-scale)))
                                 (max 1 (math/round (* vh render-scale)))])))

(defn set-render-scale! [scale]
  (set render-scale scale)
  (set render-locked true)
  (apply-render-scale!))

(defn update-render-resolution! [viewport]
  (when (and render-locked (not= viewport last-viewport))
    (apply-render-scale!))
  (set last-viewport viewport))

(defn px [x]
  (+ ui-off-x (* ui-scale x)))

(defn py [y]
  (+ ui-off-y (* ui-scale y)))

(defn sz [n]
  (* ui-scale n))

(defn pt [x y]
  [(px x) (py y)])

(defn pts [points]
  (map (fn [p] (pt (p 0) (p 1))) points))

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
  (let [[x y] (pt 30 300)]
    (fbl.draw/rectangle! [x y (sz 420) (sz 74)] [22 34 48])
    (fbl.draw/rectangle-wires! [x y (sz 420) (sz 74)] (palette :border)))
  (let [[x y] (pt 72 337)]
    (fbl.draw/circle! [x y] (sz 22) (palette :warm))
    (fbl.draw/circle-wires! [x y] (sz 28) (palette :ink)))
  (let [[x y] (pt 140 337)]
    (fbl.draw/ellipse! [x y] [(sz 34) (sz 18)] (palette :cool))
    (fbl.draw/ellipse-wires! [x y] [(sz 40) (sz 24)] (palette :ink)))
  (let [a (pt 206 360)
        b (pt 230 310)
        c (pt 254 360)]
    (fbl.draw/triangle! a b c [255 120 110])
    (fbl.draw/triangle-wires! a b c (palette :ink)))
  (let [shape (pts [[296 312] [330 322] [338 352] [310 362] [282 344]])]
    (fbl.draw/polygon! shape [140 220 150])
    (fbl.draw/polygon-wires! shape (palette :ink)))
  (fbl.draw/line-2d! (pt 368 315) (pt 430 362) (palette :warm) (sz 3))
  (fbl.draw/line-2d! (pt 368 362) (pt 430 315) (palette :cool) (sz 3)))

(defn draw-text-samples! []
  (let [text-size (sz 16)
        measure (fbl.draw/text-size "measured box" text-size
                                    {:font font :spacing (sz 1)})
        box-w (+ (measure :width) (sz 20))
        box-h (+ (measure :height) (sz 12))
        [bx by] (pt 30 390)]
    (fbl.draw/rectangle! [bx by box-w box-h] [32 52 70])
    (fbl.draw/rectangle-wires! [bx by box-w box-h] (palette :cool))
    (let [[tx ty] (pt 40 396)]
      (fbl.draw/text! "measured box" tx ty text-size (palette :ink)
                      {:font font :spacing (sz 1)})))
  (let [[x y] (pt 30 26)]
    (fbl.draw/text! "Fabula UI Demo"
                    x y (sz 30) (palette :ink)
                    {:font font :spacing (sz 1)}))
  (let [[x y] (pt 30 70)]
    (fbl.draw/text! "A wrapped paragraph aligned left with a TTF font, sized by the engine and drawn as one overlay item."
                    x y (sz 16) (palette :muted)
                    {:font font :width (sz 330) :line-height 1.35 :spacing (sz 1)}))
  (let [[x y] (pt 242 162)]
    (fbl.draw/text! "centered"
                    x y (sz 16) (palette :warm)
                    {:font font :align :center :spacing (sz 1)}))
  (let [[x y] (pt 438 186)]
    (fbl.draw/text! "right"
                    x y (sz 16) (palette :cool)
                    {:font font :align :right :spacing (sz 1)}))
  (let [[x y] (pt 30 232)
        settings (fbl.render/settings)
        resolution (settings :resolution)]
    (fbl.draw/text! (string "render " (resolution 0) "x" (resolution 1)
                            "   F1 25%   F2 50%   F3 75%   F4 100%")
                    x y (sz 14) (palette :muted)
                    {:font font :spacing (sz 1)})))

(defn draw-sprites! []
  (fbl.draw/texture! sprites (pt 30 470)
                     {:size [(sz 128) (sz 64)]
                      :rotation -8
                      :origin [(sz 64) (sz 32)]
                      :color [255 255 255 235]})
  (fbl.draw/text! "texture!" (px 176) (py 492) (sz 16) (palette :muted)
                  {:font font :spacing (sz 1)})
  (fbl.draw/sprite! sprites sprite-frame [32 32] (pt 176 520)
                    {:scale (sz 2) :origin [(sz 32) (sz 32)] :rotation 0})
  (fbl.draw/text! "sprite!" (px 280) (py 532) (sz 16) (palette :muted)
                  {:font font :spacing (sz 1)}))

(defn draw-input! []
  (let [[x y] (pt 30 600)]
    (fbl.draw/rectangle! [x y (sz 420) (sz 44)] [10 16 24])
    (fbl.draw/rectangle-wires! [x y (sz 420) (sz 44)] (palette :warm)))
  (let [[x y] (pt 42 612)]
    (fbl.draw/text! (string "Name: " typed "_")
                    x y (sz 18) (palette :ink)
                    {:font font :spacing (sz 1)}))
  (let [[x y] (pt 30 656)]
    (fbl.draw/text! (string "submitted: " (if (= "" submitted) "-" submitted))
                    x y (sz 16) (palette :muted)
                    {:font font :spacing (sz 1)}))
  (let [[x y] (pt 30 682)]
    (fbl.draw/text! "Type to edit. Backspace deletes. Enter submits."
                    x y (sz 14) (palette :muted)
                    {:font font :spacing (sz 1)})))

(defn draw-world-marker! []
  (when (fbl.camera/world-to-screen [0 2.1 0])
    (let [projected (fbl.camera/world-to-screen [0 2.1 0])
          x ((projected :pos) 0)
          y ((projected :pos) 1)]
      (fbl.draw/line-2d! [x y] [x (- y (sz 34))] (palette :warm) (sz 2))
      (fbl.draw/line-2d! [x (- y (sz 34))] [(- x (sz 28)) (- y (sz 34))] (palette :warm) (sz 1))
      (fbl.draw/triangle! [x (- y (sz 44))]
                          [(- x (sz 8)) (- y (sz 32))]
                          [(+ x (sz 8)) (- y (sz 32))]
                          (palette :warm))
      (fbl.draw/text! "crate"
                      (+ x (sz 34)) (- y (sz 40)) (sz 16) (palette :warm)
                      {:font font :align :left :spacing (sz 1)}))))

(defn create! []
  (update-ui-transform!)
  (set font (fbl.render/load-font! font-path 36))
  (set sprites (fbl.render/load-texture! (string asset-dir "sprites.png")))
  (set cube (fbl.render/gen-mesh! {:kind :cube :size [1.4 1.4 1.4]} [255 214 140]))
  (set crate (fbl.ent/new! :ui-demo {:mesh cube :pos [0 1 0]}))
  (fbl.camera/set-mode! :orbit {:center [0 1 0] :distance 9 :yaw 0.65 :pitch 0.4}))

(defn update! [frame]
  (let [dt (frame :delta)
        viewport ((fbl.render/settings) :viewport)]
    (update-render-resolution! viewport)
    (update-ui-transform!)
    (update-text!)
    (when (fbl.input/just-pressed? :res-25) (set-render-scale! 0.25))
    (when (fbl.input/just-pressed? :res-50) (set-render-scale! 0.5))
    (when (fbl.input/just-pressed? :res-75) (set-render-scale! 0.75))
    (when (fbl.input/just-pressed? :res-100) (set-render-scale! 1.0))
    (set sprite-time (+ sprite-time dt))
    (when (>= sprite-time sprite-delay)
      (set sprite-time 0)
      (set sprite-frame (if (= sprite-frame 0) 1 0)))
    (fbl.draw/grid! 12 1)
    (fbl.draw/plane! [0 0 0] [5 5] [24 34 46])
    (draw-world-marker!)
    (let [[x y] (pt 16 16)]
      (fbl.draw/rectangle! [x y (sz 452) (sz 256)] (palette :panel))
      (fbl.draw/rectangle-wires! [x y (sz 452) (sz 256)] (palette :border)))
    (draw-text-samples!)
    (draw-shapes!)
    (fbl.draw/spline! (pts [[30 452] [110 430] [190 460] [270 428] [350 452] [430 434]])
                      (palette :cool)
                      {:kind :catmull-rom :thickness (sz 3)})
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
  (set submitted "")
  (set render-scale 1)
  (set render-locked false)
  (set last-viewport nil))

(fbl.scene/register! {:demo {:create create! :update update! :destroy destroy!}}
                    {:start-only [:demo]})
