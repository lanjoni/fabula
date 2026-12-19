(import fbl/draw :as fbl.draw)
(import fbl/input :as fbl.input)
(import fbl/render :as fbl.render)

(def font-path "examples/robot-arena/assets/ui-font.ttf")
(def font-size 36)
(def scales [0.75 1.0 1.25 1.5 2.0])

(var font nil)

(defn load!
  "Load the shared UI font and reset the overlay scale."
  []
  (when (nil? font)
    (set font (fbl.render/load-font! font-path font-size))
    (fbl.render/set-ui-scale! 1)))

(defn unload!
  "Release the UI font and restore the default overlay scale."
  []
  (when font
    (fbl.render/unload-font! font))
  (set font nil)
  (fbl.render/set-ui-scale! 1))

(defn draw-text!
  "Queue overlay text in the shared UI font."
  [text x y size color &opt opts]
  (fbl.draw/text! text x y size color
                   (merge {:font font :spacing 1} (or opts {}))))

(defn step-scale!
  "Move the overlay UI scale one preset up or down."
  [dir]
  (let [current (fbl.render/ui-scale)]
    (var index 0)
    (var best-diff 1000000)
    (for i 0 (length scales)
      (let [d (math/abs (- (scales i) current))]
        (when (< d best-diff)
          (set best-diff d)
          (set index i))))
    (set index (min (max (+ index dir) 0) (dec (length scales))))
    (fbl.render/set-ui-scale! (scales index))))

(defn scale-label
  "Format the current overlay UI scale as a percentage."
  []
  (string (math/round (* 100 (fbl.render/ui-scale))) "%"))

(defn pointer-units
  "Convert the pointer from viewport pixels to overlay UI units."
  []
  (when-let [pointer (fbl.input/pointer-pos)]
    (let [scale (fbl.render/ui-scale)]
      [(/ (pointer 0) scale) (/ (pointer 1) scale)])))
