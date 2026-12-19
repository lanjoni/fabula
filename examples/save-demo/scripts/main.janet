(import fbl/camera :as fbl.camera)
(import fbl/draw :as fbl.draw)
(import fbl/input :as fbl.input)
(import fbl/scene :as fbl.scene)
(import fbl/storage :as fbl.storage)

(def save-key "slot-1")
(def col-floor [26 42 58])
(def col-cube [255 196 120])
(def col-panel [16 24 34 220])
(def col-ink [235 241 245])
(def col-muted [170 190 205])

(fbl.input/configure!
  {:key->action {32 :add
                 83 :save
                 76 :load
                 68 :delete}})

(var score 0)
(var best 0)
(var status "new game")

(defn snapshot []
  {:score score :best best})

(defn decode [text]
  (let [f (fiber/new (fn [] (unmarshal text)) :ti)
        res (resume f)]
    (when (= (fiber/status f) :dead) res)))

(defn valid-save? [data]
  (and (or (table? data) (struct? data))
       (number? (get data :score))
       (number? (get data :best))))

(defn load-save! []
  (if (not (fbl.storage/has? save-key))
    (do (set status "no save slot") false)
    (let [bytes (fbl.storage/read save-key)
          data (if bytes (decode bytes) nil)]
      (if (valid-save? data)
        (do
          (set score (data :score))
          (set best (data :best))
          (set status (string "loaded score " score))
          true)
        (do (set status "save slot is unreadable") false)))))

(defn save! []
  (fbl.storage/write! save-key (string (marshal (snapshot))))
  (set status (string "saved score " score)))

(defn delete! []
  (if (fbl.storage/delete! save-key)
    (set status "save deleted")
    (set status "no save to delete")))

(defn create! []
  (fbl.camera/set-mode! :orbit {:center [0 1.2 0] :distance 10 :yaw 0.8 :pitch 0.45})
  (set score 0)
  (set best 0)
  (if (fbl.storage/has? save-key)
    (when (not (load-save!))
      (set status "new game (unreadable save slot)"))
    (set status "new game (press S to save)")))

(defn update! [_frame]
  (when (fbl.input/just-pressed? :add)
    (set score (+ score 1))
    (when (> score best) (set best score))
    (set status "score increased (press S to save)"))
  (when (fbl.input/just-pressed? :save) (save!))
  (when (fbl.input/just-pressed? :load) (load-save!))
  (when (fbl.input/just-pressed? :delete) (delete!))

  (fbl.draw/grid! 12 1)
  (fbl.draw/plane! [0 0 0] [7 7] col-floor)
  (let [h (+ 0.5 (* 0.25 (min 12 score)))]
    (fbl.draw/cube! [0 (/ h 2) 0] [0.5 (/ h 2) 0.5] col-cube)
    (fbl.draw/cube-wires! [0 (/ h 2) 0] [0.55 (/ h 2) 0.55] [190 230 255]))
  (fbl.draw/rectangle! [14 12 560 104] col-panel)
  (fbl.draw/text! "fabula save-demo: persistent key/value data for native and web" 26 22 19 col-ink)
  (fbl.draw/text! (string "score " score "   best " best) 26 50 20 [255 210 140])
  (fbl.draw/text! (string "status: " status) 26 78 17 col-muted)
  (fbl.draw/text! "Space: +1 score   S: save   L: load   D: delete" 26 100 16 col-muted)
  (fbl.draw/text! "Native writes save/slot-1; web uses browser storage." 26 574 15 col-muted))

(defn destroy! []
  (set status "new game"))

(fbl.scene/register! {:world {:create create! :update update! :destroy destroy!}})
(fbl.scene/switch! :world)
