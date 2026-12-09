(defn distance
  "Measure distance on the XZ plane."
  [[ax _ az] [bx _ bz]]
  (math/sqrt (+ (math/pow (- ax bx) 2) (math/pow (- az bz) 2))))

(defn direction
  "Return a unit XZ direction or zero."
  [from to]
  (let [dist (distance from to)]
    (if (> dist 0.001)
      [(/ (- (to 0) (from 0)) dist) (/ (- (to 2) (from 2)) dist)]
      [0 0])))

(defn at-height
  "Replace the Y coordinate of a position."
  [pos y]
  [(pos 0) y (pos 2)])
