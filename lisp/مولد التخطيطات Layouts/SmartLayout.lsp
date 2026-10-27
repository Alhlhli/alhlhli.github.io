\xEF\xBB\xBF;;; ============================================================================
;;; BL2LA v3.9.2 - Complete 3-Page Suite: Layout Creator, Manager & Model Plot
;;; تم الإنشاء: م/ عامر الحلحلي | https://alhlhli.github.io/
;;; ----------------------------------------------------------------------------
;;; v3.9.2 UX & Code Quality Enhancements:
;;;   * "Open Folder" (فتح المجلد) converted from a toggle to a direct action
;;;     button in Model Plot (PP) and Layout Manager, auto-creating/opening the
;;;     target folder in Windows Explorer with a single click.
;;;   * Compacted width of the Model Plot (PP) dialog (لوحة الطباعة) and refined
;;;     row proportions across all 3 pages for a sleek, ergonomic layout.
;;;   * Improved UX: dynamic field enable/disable (mode_tile) for Label, Scale,
;;;     and Titleblock attributes; instant Enter-key apply on name fields;
;;;     double-click layout activation in Manager; completed 3rd Titleblock
;;;     placement mode (New Model Row).
;;;   * Codebase cleanup: removed all dead functions, unused dictionary keys,
;;;     obsolete option keys, and redundant registry writes; fixed DXF filter in
;;;     bl2:apply-nopale, path escaping in bl2:ps-dirs, and local var scoping.
;;; ----------------------------------------------------------------------------
;;; Commands:
;;;   BL2LA      Opens Page 1 (Layout Creator from Model Space Blocks)
;;;   PP         Opens Page 3 directly (Direct Model Space Batch Plotter)
;;;   BL2PRESET  Save / Load / Delete / List named settings presets
;;;
;;; v3.7.0 changes (over v3.6.0):
;;;   * Layout Manager (Page 2): Ctrl / Shift multi-select on Drawing Layouts
;;;     list (Move Up/Down, Delete Selected, Update Plotter, Rename, Plot Selected)
;;;   * Fixed 0-byte PDF plotting: automatic AutoCAD PDF (.pc3) device selection,
;;;     plot info refresh before PlotToFile, file-size verification (> 0 bytes),
;;;     fallback PDF drivers, and command-line -PLOT fallback
;;;   * Added "Convert to PDF without printing" option & button in Model Plot (PP)
;;;   * Added "Single PDF File" vs "Multiple PDF Files" option in Model Plot (PP)
;;;   * Added Ready-Made Sheet Frame insertion (A4 to A0) at bottom of Page 3 (PP)
;;;     with Drawing Unit verification (Auto/mm/cm/m/inch), Orientation
;;;     (Landscape/Portrait), Polyline or Block option, placed on layer "am-fr"
;;;
;;; v3.6.0 changes (over v3.5.0):
;;;   FIXES
;;;   * GetPaperMargins now uses the correct 2-argument signature
;;;     (hardware margin compensation really works now)
;;;   * Rename All keeps {name} (original names are captured before the
;;;     temporary renaming) and never leaves __BL2TMP_ names behind
;;;   * "Lineweights" toggle no longer disables plot styles (CTB/STB)
;;;   * Plotter choice is now restored from the registry
;;;   * Plot-to-file failure no longer falls back to a physical printer
;;;   * Added CTB files are copied to the Plot Styles folder
;;;   * Arabic is the default language on first run
;;;   * Layout names: back-quote is cleaned; Defpoints layer is reused safely;
;;;     Check Layout survives missing scale; Plot All disables BACKGROUNDPLOT
;;;   STABILITY
;;;   * Global *error* handler restores system variables
;;;   * Media (sheet) is verified against the real paper size (+/- 2 mm)
;;;   * Frame counting on Page 3 is cached (no re-scan on every click)
;;;   FEATURES
;;;   * Rotated block frames: true frame size + viewport twist
;;;   * Smart PDF names (DWG name + attribute / number), folder auto-created
;;;   * Real Windows folder browser for "Save in"
;;;   * Natural sort (E-2 before E-10) in the Manager
;;;   * Update Plotter re-selects the matching media for every layout
;;;   * Page-setup reuse: first layout is configured, the rest use CopyFrom
;;;   * Multi-page PDF via DSD + -PUBLISH (experimental button in Manager)
;;;   * Named presets (BL2PRESET)
;;;   * Log file next to the DWG (<drawing>_BL2LA.log)
;;;   * Plot style (CTB) selector on Page 1 + warning when drawing uses STB
;;; ============================================================================

(vl-load-com)

(setq bl2:ver "3.9.2"
      ;; same registry key as v3.5 so existing user settings are kept
      bl2:reg "HKEY_CURRENT_USER\\Software\\BL2LA_v35"
      ;; sign applied to the frame rotation when twisting the viewport
      ;; (if rotated frames appear upside-down/rotated twice, change to -1.0)
      bl2:twist-sign 1.0)

;;; ============================================================================
;;; 1. Core Utilities & Safe ActiveX Wrappers
;;; ============================================================================

(defun bl2:str (v)
  (cond ((null v) "")
        ((= (type v) 'STR) v)
        ((= (type v) 'INT) (itoa v))
        ((numberp v) (rtos v 2 2))
        (T (vl-princ-to-string v))))

(defun bl2:trim (s)
  (vl-string-trim " \t\r\n" (bl2:str s)))

(defun bl2:pad (n width / s)
  (setq s (itoa (max 0 (fix n))))
  (while (< (strlen s) width) (setq s (strcat "0" s)))
  s)

(defun bl2:digits-p (s)
  (and (= (type s) 'STR) (> (strlen s) 0)
       (vl-every '(lambda (c) (<= 48 c 57)) (vl-string->list s))))

(defun bl2:alpha-p (ch)
  (or (<= 65 ch 90) (<= 97 ch 122)))

(defun bl2:alnum-p (ch)
  (or (bl2:alpha-p ch) (<= 48 ch 57)))

(defun bl2:first (lst / hit)
  (foreach x lst (if (and (null hit) x) (setq hit x)))
  hit)

(defun bl2:pos (item lst / i hit)
  (setq i 0)
  (foreach x lst
    (if (and (null hit) (equal x item)) (setq hit i))
    (setq i (1+ i)))
  hit)

(defun bl2:idx (item lst / p)
  (setq p (bl2:pos item lst))
  (if p p 0))

(defun bl2:pos-ci (item lst / u i hit)
  (setq u (strcase (bl2:str item)) i 0)
  (foreach x lst
    (if (and (null hit) (= (strcase (bl2:str x)) u)) (setq hit i))
    (setq i (1+ i)))
  hit)

(defun bl2:idx-ci (item lst / p)
  (setq p (bl2:pos-ci item lst))
  (if p p 0))

;;; Multi-select list_box index helpers (Ctrl / Shift support)
(defun bl2:parse-sel (val maxn / s i n ch tok raw out)
  (cond
    ((numberp val) (setq raw (list (fix val))))
    ((listp val)
     (foreach x val
       (if (numberp x) (setq raw (cons (fix x) raw)))))
    ((= (type val) 'STR)
     (setq s (bl2:trim val) n (strlen s) i 1 tok "")
     (while (<= i (1+ n))
       (setq ch (if (<= i n) (substr s i 1) " "))
       (if (bl2:digits-p ch)
         (setq tok (strcat tok ch))
         (if (/= tok "")
           (setq raw (cons (atoi tok) raw) tok "")))
       (setq i (1+ i)))))
  (foreach idx (reverse raw)
    (if (and (>= idx 0) (or (<= maxn 0) (< idx maxn)) (not (member idx out)))
      (setq out (cons idx out))))
  (setq out (vl-sort out '<))
  (if (and (null out) (> maxn 0)) '(0) out))

(defun bl2:sel-str (idxs / s)
  (setq s "")
  (foreach i idxs
    (if (numberp i)
      (setq s (if (= s "") (itoa (fix i)) (strcat s " " (itoa (fix i)))))))
  (if (= s "") "0" s))


(defun bl2:assoc-ci (key alist / u hit)
  (setq u (strcase (bl2:str key)))
  (foreach pair alist
    (if (and (null hit) (= (type (car pair)) 'STR) (= (strcase (car pair)) u))
      (setq hit pair)))
  hit)

(defun bl2:aset (alist key val / out hit)
  (foreach pair alist
    (if (and (null hit) (equal (car pair) key))
      (setq out (cons (cons key val) out) hit T)
      (setq out (cons pair out))))
  (reverse (if hit out (cons (cons key val) out))))

(defun bl2:aget (alist key)
  (cdr (assoc key alist)))

(defun bl2:list-replace (lst idx val / i out)
  (setq i 0)
  (foreach x lst
    (setq out (cons (if (= i idx) val x) out)
          i (1+ i)))
  (reverse out))

(defun bl2:list-swap (lst i j / vi vj)
  (setq vi (nth i lst)
        vj (nth j lst)
        lst (bl2:list-replace lst i vj))
  (bl2:list-replace lst j vi))

(defun bl2:errmsg (r)
  (if (vl-catch-all-error-p r) (vl-catch-all-error-message r) ""))

(defun bl2:arr (v / r)
  (cond ((= (type v) 'VARIANT) (bl2:arr (vlax-variant-value v)))
        ((= (type v) 'SAFEARRAY)
         (setq r (vl-catch-all-apply 'vlax-safearray->list (list v)))
         (if (vl-catch-all-error-p r) nil r))
        ((= (type v) 'LIST) v)
        (T nil)))

(defun bl2:2d-pt (x y / sa)
  (setq sa (vlax-make-safearray vlax-vbDouble '(0 . 1)))
  (vlax-safearray-fill sa (list (* 1.0 x) (* 1.0 y)))
  sa)

(defun bl2:get (obj prop / r)
  (setq r (vl-catch-all-apply 'vlax-get-property (list obj prop)))
  (if (vl-catch-all-error-p r) nil r))

(defun bl2:put (obj prop val / r)
  (setq r (vl-catch-all-apply 'vlax-put-property (list obj prop val)))
  (not (vl-catch-all-error-p r)))

(defun bl2:getvar (name / r)
  (setq r (vl-catch-all-apply 'getvar (list name)))
  (if (vl-catch-all-error-p r) nil r))

(defun bl2:setvar (name val)
  (if (not (vl-catch-all-error-p (vl-catch-all-apply 'getvar (list name))))
    (vl-catch-all-apply 'setvar (list name val))))

(defun bl2:acad-doc (/ acad doc)
  (setq acad (vl-catch-all-apply 'vlax-get-acad-object nil))
  (if (or (vl-catch-all-error-p acad) (null acad))
    nil
    (progn
      (setq doc (vl-catch-all-apply 'vla-get-ActiveDocument (list acad)))
      (if (or (vl-catch-all-error-p doc) (null doc))
        nil
        (list acad doc)))))

;;; --- Natural sort (E-2 < E-10) ----------------------------------------------

(defun bl2:nat-chunks (s / i n ch cur isd out d)
  (setq s (strcase (bl2:str s)) n (strlen s) i 1 cur "" isd nil)
  (while (<= i n)
    (setq ch (substr s i 1)
          d (if (bl2:digits-p ch) T nil))
    (if (and (/= cur "") (not (eq d isd)))
      (setq out (cons (cons isd cur) out) cur ""))
    (setq isd d
          cur (strcat cur ch)
          i (1+ i)))
  (if (/= cur "") (setq out (cons (cons isd cur) out)))
  (reverse out))

(defun bl2:nat-less (a b / ca cb res x y nx ny)
  (setq ca (bl2:nat-chunks a) cb (bl2:nat-chunks b))
  (while (and ca cb (null res))
    (setq x (car ca) y (car cb))
    (cond
      ((and (car x) (car y))
       (setq nx (atoi (cdr x)) ny (atoi (cdr y)))
       (cond
         ((/= nx ny) (setq res (if (< nx ny) 1 2)))
         ((/= (cdr x) (cdr y))
          (setq res (if (< (strlen (cdr x)) (strlen (cdr y))) 1 2)))))
      ((/= (cdr x) (cdr y))
       (setq res (if (< (cdr x) (cdr y)) 1 2))))
    (setq ca (cdr ca) cb (cdr cb)))
  (cond ((= res 1) T)
        ((= res 2) nil)
        (T (if (and (null ca) cb) T nil))))

;;; --- Drawing folder / name helpers & log file -------------------------------

(defun bl2:docs-pdf-dir (/ up docs p)
  (setq up (bl2:trim (getenv "USERPROFILE")))
  (if (= up "") (setq up "C:\\Users\\Public"))
  (while (and (> (strlen up) 1) (member (substr up (strlen up) 1) '("\\" "/")))
    (setq up (substr up 1 (1- (strlen up)))))
  (setq docs (strcat up "\\Documents"))
  (if (not (vl-file-directory-p docs))
    (vl-catch-all-apply 'vl-mkdir (list docs)))
  (setq p (strcat docs "\\print pdf"))
  (if (not (vl-file-directory-p p))
    (vl-catch-all-apply 'vl-mkdir (list p)))
  p)

(defun bl2:dwg-dir (/ p titled)
  (setq titled (bl2:getvar "DWGTITLED")
        p (bl2:trim (bl2:getvar "DWGPREFIX")))
  (while (and (> (strlen p) 1) (member (substr p (strlen p) 1) '("\\" "/")))
    (setq p (substr p 1 (1- (strlen p)))))
  (if (and (not (equal titled 0)) (/= p "") (vl-file-directory-p p))
    p
    (bl2:docs-pdf-dir)))

(defun bl2:dwg-base (/ n)
  (setq n (vl-filename-base (bl2:str (bl2:getvar "DWGNAME"))))
  (if (or (null n) (= n "")) "Drawing" n))

(defun bl2:write-log (title lines / path f)
  (if lines
    (progn
      (setq path (strcat (bl2:dwg-dir) "\\" (bl2:dwg-base) "_BL2LA.log")
            f (vl-catch-all-apply 'open (list path "a")))
      (if (and f (not (vl-catch-all-error-p f)))
        (progn
          (write-line (strcat "==== BL2LA v" bl2:ver " | " title " | "
                              (rtos (getvar "CDATE") 2 6) " ====") f)
          (foreach l lines (write-line (bl2:str l) f))
          (close f)
          (princ (strcat "\nBL2LA log: " path))
          path)))))

;;; ============================================================================
;;; 2. Bilingual Dictionary (English & Arabic - All 3 Pages & Buttons)
;;; ============================================================================

(setq bl2:dict
  '(("TITLE"        "BL2LA - Automated Layout Creator"          "BL2LA - أداة إنشاء اللوحات الذكية")
    ("MGR_TITLE"    "BL2LA - Layout & Plot Manager"             "BL2LA - إدارة اللوحات والطباعة")
    ("MP_TITLE"     "PP - Direct Model Space Plotter"           "PP - الطباعة المباشرة من الموديل")
    ("GRP_BLOCK"    "1. Source Block (Model Space)"             "1. البلوك المصدري (Model Space)")
    ("LBL_BLOCK"    "Block Name:"                               "اسم البلوك:")
    ("BTN_PICK"     "Pick <"                                    "اختيار <")
    ("GRP_SETUP"    "2. Sheet & Plot Setup (Defpoints: Color 8)" "2. الورقة والطباعة (Defpoints: رمادي 8)")
    ("LBL_SHEET"    "Sheet Size:"                               "مقاس الورقة:")
    ("LBL_ORIENT"   "Orientation:"                              "الاتجاه:")
    ("AUTO"         "Auto"                                      "تلقائي")
    ("LAND"         "Landscape"                                 "أفقي")
    ("PORT"         "Portrait"                                  "رأسي")
    ("LBL_DEV"      "Plotter:"                                  "الطابعة:")
    ("LBL_MARGIN"   "Margin (mm):"                              "الهامش (مم):")
    ("TGL_LW"       "Lineweights"                               "أوزان الخطوط")
    ("TGL_TR"       "Transparency"                              "الشفافية")
    ("TGL_ONE"      "Test 1 Sheet"                              "تجربة لوحة واحدة")
    ("TGL_AUTOMGR"  "Open Manager after creation"               "فتح إدارة اللوحات بعد الإنشاء")
    ("GRP_NAMING"   "3. Easy Naming & Order"                    "3. الترتيب وخيارات التسمية المبسطة")
    ("LBL_ORDER"    "Order:"                                    "الترتيب:")
    ("RTL"          "Right to Left"                             "يمين لليسار")
    ("LTR"          "Left to Right"                             "يسار لليمين")
    ("LBL_NMODE"    "Naming Way:"                               "طريقة التسمية:")
    ("NM_PREF_NUM"  "1. Prefix + Number (E-01)"                 "1. بادئة + رقم (E-01)")
    ("NM_ATTR_ONLY" "2. Attribute Only"                         "2. قيمة الأتربيوت فقط")
    ("NM_ATTR_NUM"  "3. Attribute + Number"                     "3. أتربيوت + رقم تسلسلي")
    ("NM_BLK_NUM"   "4. Block + Number"                         "4. اسم البلوك + رقم")
    ("NM_CUSTOM"    "5. Custom Pattern"                         "5. صيغة مخصصة")
    ("LBL_PREF"     "Prefix/Sep:"                               "البادئة/الفاصل:")
    ("LBL_START"    "Start #:"                                  "يبدأ من:")
    ("LBL_DIGITS"   "Digits:"                                   "الخانات:")
    ("LBL_ATTR"     "Attribute:"                                "الأتربيوت:")
    ("LBL_PAT"      "Pattern:"                                  "الصيغة:")
    ("GRP_LABEL"    "4. Sheet Text Label & Position"            "4. العنوان النصي على اللوحة وموقعه")
    ("TGL_LBL"      "Add Text Label on Sheet"                   "إضافة عنوان نصي على اللوحة")
    ("LBL_LPOS"     "Position:"                                 "الموقع:")
    ("POS_NONE"     "Not Set (Off)"                             "غير محدد")
    ("POS_TC"       "Top - Center"                              "أعلى - وسط")
    ("POS_TR"       "Top - Right"                               "أعلى - يمين")
    ("POS_TL"       "Top - Left"                                "أعلى - يسار")
    ("POS_BC"       "Bottom - Center"                           "أسفل - وسط")
    ("POS_BR"       "Bottom - Right"                            "أسفل - يمين")
    ("POS_BL"       "Bottom - Left"                             "أسفل - يسار")
    ("POS_RC"       "Right - Center"                            "يمين - وسط")
    ("POS_LC"       "Left - Center"                             "يسار - وسط")
    ("LBL_LSRC"     "Content:"                                  "المحتوى:")
    ("LS_NAME"      "1. Layout Name"                            "1. اسم اللوحة")
    ("LS_BLK_NAME"  "2. Block + Layout"                         "2. البلوك + اللوحة")
    ("LS_ATTR"      "3. Attribute Value"                        "3. قيمة الأتربيوت")
    ("LS_CUSTOM"    "4. Custom Text"                            "4. نص مخصص")
    ("LBL_LTXT"     "Label Text:"                               "نص العنوان:")
    ("LBL_LHT"      "Height:"                                   "الارتفاع:")
    ("LBL_LSTY"     "Style:"                                    "النمط:")
    ("GRP_ITEMS"    "5. Layouts List & Individual Edit"         "5. قائمة اللوحات وتعديل الأسماء")
    ("LBL_EDIT"     "Name:"                                     "الاسم:")
    ("BTN_APPLY"    "Apply"                                     "تطبيق")
    ("BTN_CLEAR"    "Clear"                                     "مسح")
    ("BTN_RESET"    "Reset"                                     "إعادة")
    ("GRP_PREV"     "6. Live Sheet, Frame & Label Preview"      "6. المعاينة الحية للورقة والإطار والعنوان")
    ("BTN_LANG"     "العربية"                                   "English")
    ("BTN_CHECK"    "Check Layout"                              "فحص اللوحة")
    ("BTN_MGR"      "Layout Manager >"                          "إدارة اللوحات >")
    ("BTN_MPLOT"    "Model Plot (PP) >"                         "طباعة الموديل (PP) >")
    ("BTN_OK"       "★ Create Layouts ★"                        "★  إنشاء اللوحات  ★")
    ("BTN_CANCEL"   "Cancel"                                    "إلغاء")
    ("MGR_GRP_LIST" "1. Drawing Layouts (Ctrl+Shift Multi-Select)" "1. لوحات الرسم الحالية (يدعم التحديد المتعدد Ctrl+Shift)")
    ("BTN_MUP"      "Move Up ^"                                 "تحريك لأعلى ^")
    ("BTN_MDN"      "Move Down v"                               "تحريك لأسفل v")
    ("BTN_MSORT"    "Sort A-Z"                                  "ترتيب أ-ي")
    ("BTN_MREV"     "Reverse"                                   "عكس الترتيب")
    ("BTN_MDEL"     "Delete Sel"                                "حذف المحدد")
    ("BTN_MDELALL"  "Delete All"                                "حذف الكل")
    ("MGR_GRP_REN"  "2. Rename Layouts (Single or Batch Series)" "2. إعادة تسمية اللوحات (فردي أو تسلسلي للكل)")
    ("MGR_LBL_NEW"  "Selected Name:"                            "اسم المحددة:")
    ("BTN_MREN"     "Rename One"                                "تسمية المحدد")
    ("MGR_LBL_PAT"  "Batch Pattern:"                            "صيغة الكل:")
    ("BTN_MRENALL"  "Rename All"                                "تسمية الكل")
    ("MGR_GRP_DEV"  "3. Update Plotter for Drawing Layouts"     "3. تحديث نوع الطابعة للوحات الرسم")
    ("BTN_MDEVONE"  "Apply to Sel"                              "تحديث المحدد")
    ("BTN_MDEVALL"  "Apply to ALL"                              "تحديث الكل")
    ("MGR_GRP_PLOT" "4. Batch Plot & Publish"                   "4. الطباعة الجماعية والنشر (Plot & Publish)")
    ("BTN_MPLOTONE" "Plot Selected"                             "طباعة المحدد")
    ("BTN_MPLOTALL" "Plot All Layouts"                          "طباعة جميع اللوحات")
    ("BTN_MPUBLISH" "Open PUBLISH"                              "فتح أمر PUBLISH")
    ("BTN_MPDF"     "Multi-page PDF"                            "PDF متعدد الصفحات")
    ("BTN_MBACK"    "< Creator Page"                            "< صفحة الإنشاء")
    ("BTN_MCLOSE"   "Close"                                     "إغلاق")
    ;; Page 3 (Direct Model Plot - PP)
    ("MP_GRP_SET"   "Setting"                                   "إعدادات الطابعة والورقة (Setting)")
    ("MP_LBL_CTB"   "Plot Style:"                               "نمط الطباعة:")
    ("BTN_ADD"      "Add"                                       "إضافة")
    ("MP_GRP_MTH"   "Print Method"                              "طريقة تحديد الإطارات (Print Method)")
    ("MP_R_BLK"     "Block ( : )"                               "بلوك (Block)")
    ("MP_R_RECT"    "Rectangle"                                 "مستطيل (Rectangle)")
    ("MP_R_ALL"     "All"                                       "الكل (All)")
    ("MP_LBL_NAME"  "Name:"                                     "الاسم:")
    ("MP_LBL_LAY"   "Layer:"                                    "الطبقة:")
    ("MP_LBL_COP"   "Copies:"                                   "النسخ:")
    ("MP_LBL_ORI"   "D.Orientation:"                            "اتجاه الورقة:")
    ("MP_TGL_ALL"   "Print All in Model"                        "طباعة الكل في الموديل")
    ("MP_GRP_SCL"   "Plot Scale"                                "مقياس الطباعة (Plot Scale)")
    ("MP_R_FIT"     "Fit To Paper"                              "ملاءمة للورقة (Fit To Paper)")
    ("MP_R_CUST"    "Custom"                                    "مخصص (Custom)")
    ("MP_GRP_FILE"  "Plot To File"                              "حفظ كملف (Plot To File)")
    ("MP_LBL_SAVE"  "Save in:"                                  "المجلد:")
    ("MP_GRP_SORT"  "Sort"                                      "ترتيب الطباعة (Sort)")
    ("MP_S_NORM"    "Normal"                                    "طبيعي (Normal)")
    ("MP_S_LTR"     "Left->Right"                               "يسار->يمين")
    ("MP_S_RTL"     "Right->Left"                               "يمين->يسار")
    ("MP_S_TTB"     "Top->Bottom"                               "أعلى->أسفل")
    ("BTN_MP_RUN"   "★ Print Now ★"                             "★  طباعة الآن  ★")
    ("MSG_FOUND"    "Valid Refs"                                "النسخ الصالحة")
    ("MSG_BAD"      "Invalid"                                   "غير صالحة")
    ("MSG_TAGS"     "Attributes"                                "الأتربيوت")
    ("MSG_NONE"     "None"                                      "لا يوجد")
    ("MSG_NOBLK"    "No matching frames found in Model Space."  "لا توجد إطارات مطابقة في مساحة الموديل.")
    ("MSG_PICK"     "Select a block reference in Model Space"   "اختر بلوك الإطار في مساحة الموديل")
    ("MSG_PICKLAY"  "Select an object on the rectangle layer"   "اختر عنصراً لتحديد طبقة المستطيلات")
    ("MSG_SELFRM"   "Select frames to print in Model Space"     "حدد الإطارات المراد طباعتها في الموديل")
    ("MSG_NOTINS"   "Selected object is not a block reference." "العنصر المحدد ليس بلوكاً.")
    ("MSG_NOTRECT"  "Selected object is not a polyline."        "العنصر المحدد ليس بولي لاين (مستطيل).")
    ("MSG_MRGBIG"   "Margin is too large for the selected sheet." "الهامش كبير جداً ولا يترك مساحة للطباعة.")
    ("MSG_BADDEV"   "Plot device unavailable"                   "الطابعة غير متوفرة")
    ("MSG_BADSHT"   "Sheet size unavailable on this device"     "مقاس الورقة غير متاح في هذه الطابعة")
    ("MSG_PROG"     "Creating layout"                           "جاري إنشاء اللوحة")
    ("MSG_DONE"     "Completed"                                 "اكتمل التنفيذ")
    ("MSG_OKCNT"    "Created"                                   "تم إنشاء")
    ("MSG_ERRCNT"   "Failed"                                    "فشل")
    ("MSG_PLOTCNT"  "Plotted sheets"                            "تمت طباعة اللوحات")
    ("MSG_TOTLAY"   "Total Layouts in Drawing"                  "إجمالي اللوحات في الرسم")
    ("MSG_DEVUPD"   "Plotter updated on layouts"                "تم تحديث الطابعة على اللوحات")
    ("MSG_SCALE"    "Scale"                                     "المقياس")
    ("MSG_VP"       "Viewports"                                 "نوافذ العرض")
    ;; v3.6.0 additions
    ("MSG_STB"      "This drawing uses STB plot styles (not CTB). CTB selection is not available." "هذا الرسم يستخدم أنماط STB وليس CTB، لذلك اختيار CTB غير متاح.")
    ("MSG_MEDIAWARN" "Exact paper size not verified, best match used" "لم يتم التحقق من مقاس الورقة بدقة، تم استخدام أقرب مطابقة")
    ("MSG_NOSAVE"   "Save the drawing first (multi-page PDF needs a saved DWG)." "احفظ الرسم أولاً (ملف PDF متعدد الصفحات يحتاج رسماً محفوظاً).")
    ("MSG_PDFRUN"   "Publishing multi-page PDF"                 "جاري نشر PDF متعدد الصفحات")
    ("MSG_NODIR"    "Cannot create the output folder"           "تعذر إنشاء مجلد الحفظ")
    ("MSG_PLOTERR"  "Plot failed"                               "فشلت الطباعة")
    ("MSG_CTBCOPY"  "Could not copy the style file to the Plot Styles folder (check permissions)." "تعذر نسخ ملف النمط إلى مجلد Plot Styles (تحقق من الصلاحيات).")
    ;; v3.7.0 additions
    ("MP_LBL_FMODE"   "PDF Mode:"                               "وضع ملف PDF:")
    ("MP_R_MULTI"     "Multiple Files"                          "ملفات متعددة")
    ("MP_R_SINGLE"    "Single File (Multi-page)"                "ملف واحد (متعدد الصفحات)")
    ("BTN_MP_PDF"     "Convert to PDF"                          "تحويل إلى PDF")
    ("MP_GRP_FRM"     "Insert Ready Frames (A4-A0) [Layer: am-fr]" "إدراج لوحات جاهزة (A4-A0) [طبقة: am-fr]")
    ("MP_LBL_FSHT"    "Sheet:"                                  "المقاس:")
    ("MP_LBL_FUNIT"   "Unit:"                                   "الوحدة:")
    ("MP_LBL_FORI"    "Orient:"                                 "الاتجاه:")
    ("MP_LBL_FINFO"   "Info 10%:"                               "المعلومات 10%:")
    ("INF_RIGHT"      "Right (10%)"                             "يمين (10%)")
    ("INF_LEFT"       "Left (10%)"                              "يسار (10%)")
    ("INF_BOTTOM"     "Bottom (10%)"                            "تحت (10%)")
    ("INF_NONE"       "None"                                    "بدون")
    ("MP_R_FPOLY"     "Polyline"                                "بولي لاين")
    ("MP_R_FBLK"      "Block"                                   "بلوك")
    ("BTN_FR_INS"     "Insert Frames <"                         "إدراج لوحات <")
    ("UNIT_AUTO"      "Auto"                                    "تلقائي")
    ("UNIT_MM"        "mm"                                      "مم (mm)")
    ("UNIT_CM"        "cm"                                      "سم (cm)")
    ("UNIT_M"         "m"                                       "متر (m)")
    ("UNIT_IN"        "Inch"                                    "بوصة (in)")
    ("MSG_PICKFRM"    "Specify lower-left corner for frame (Enter to finish)" "حدد الركن السفلي الأيسر لإدراج اللوحة (Enter للإنهاء)")
    ("MSG_FRMINS"     "Inserted ready frames on layer am-fr"    "تم إدراج اللوحات الجاهزة في طبقة am-fr")
    ("MSG_PDFOK"      "PDF exported"                            "تم حفظ ملف PDF")
    ("MSG_SELCNT"     "Selected"                                "المحدد")
    ;; v3.9.0 additions: Compact non-overlapping labels, Frame Mode, Scale & Plot Styles
    ("LBL_FRMMODE"    "Frame:"                                  "الإطار:")
    ("R_FRM_MANY"     "Drawn on Plans"                          "مرسوم على المخططات")
    ("R_FRM_ONCE"     "Drawn Once (Titleblock)"                 "مرسوم مرة واحدة (كليشة)")
    ("NM_TITLE_ONLY"  "6. Plan Title ({title})"                 "6. عنوان المخطط ({title})")
    ("NM_TITLE_NUM"   "7. Plan Title + Number"                  "7. عنوان المخطط + رقم")
    ("NM_ATTR_CONT"   "8. Continue Attr Series (+1)"            "8. تكملة سلسلة الأتربيوت (+1)")
    ("LS_TITLE"       "5. Plan Title ({title})"                 "5. عنوان المخطط")
    ("GRP_TBCOMP"     "1. Single Titleblock & Plans"            "1. إعدادات الكليشة الموحدة والمخططات")
    ("LBL_TBGRP1"     "A. Titleblock & Area:"                   "أ. الكليشة والمنطقة:")
    ("BTN_TBPICK"     "Pick Titleblock <"                       "تحديد الكليشة <")
    ("BTN_TBAREA"     "Pick Empty Area <"                       "تحديد المنطقة الفارغة <")
    ("LBL_TBGRP2"     "B. Plans & Titles:"                      "ب. المخططات والعناوين:")
    ("BTN_TBPLANS"    "Select Plans & Titles <"                 "تحديد المخططات والعناوين <")
    ("BTN_TBADD1"     "+ Manual <"                              "+ يدوي <")
    ("BTN_TBCLEAR"    "Reset"                                   "تصفير")
    ("TPOS_AUTO"      "Auto (Top/Bottom)"                       "تلقائي (أعلى/أسفل)")
    ("TPOS_TOP"       "Above Plan (Top)"                        "أعلى المخطط")
    ("TPOS_BOT"       "Below Plan (Bottom)"                     "أسفل المخطط")
    ("LBL_TBPLACE"    "Method:"                                 "التركيب:")
    ("TBP_LAYOUT"     "1. Titleblock in Layout + Viewport"      "1. الكليشة في الشيت + Viewport")
    ("TBP_MSOVER"     "2. Fit Titleblock Over Plans in Model"   "2. الكليشة حول كل مخطط بالموديل")
    ("TBP_MSROW"      "3. New Model Row (Titleblock + Plan)"    "3. صف جديد بالموديل (كليشة+مخطط)")
    ("LBL_TBTATTR"    "Title Attr:"                             "العنوان:")
    ("LBL_TBTMODE"    "Mode:"                                   "التعديل:")
    ("TBM_FULL"       "1. Full = Title"                         "1. كامل النص")
    ("TBM_PART"       "2. Replace Part"                         "2. استبدال جزء")
    ("TBM_PAT"        "3. Prefix + {title}"                     "3. نص + {title}")
    ("LBL_TBTPART"    "Part:"                                   "الجزء:")
    ("LBL_TBNATTR"    "Num Attr:"                               "الترقيم:")
    ("LBL_TBNMODE"    "Format:"                                 "النمط:")
    ("TBN_CONT"       "1. Continue Series (+1)"                 "1. تكملة السلسلة (+1)")
    ("TBN_SEQ"        "2. Seq (01 / E-01)"                      "2. تسلسلي (01)")
    ("TBN_OF"         "3. Num/Total (1/10)"                     "3. من الكل (1/10)")
    ("TBN_PREFOF"     "4. Pref+Total (E-1/10)"                  "4. بادئة + الكل")
    ("TBN_KEEP"       "5. Replace Digits"                       "5. تحديث الرقم")
    ("LBL_TBNPREF"    "Prefix:"                                 "البادئة:")
    ("BTN_EDITCTB"    "Edit"                                    "تحرير")
    ("CTB_BW"         "Black & White (monochrome.ctb)"          "أسود وأبيض (monochrome.ctb)")
    ("CTB_NOPALE"     "No Pale Colors (NoPale.ctb)"             "إلغاء الألوان الباهتة")
    ("MP_TGL_OPENPDF" "Open PDF after plot"                     "فتح الملف بعد الطباعة مباشرة")
    ("BTN_OPENDIR"    "Open Folder"                             "فتح المجلد")
    ("MP_LBL_SCSEL"   "Scale:"                                  "المقياس:")
    ("MP_LBL_SC1X"    "1 :"                                     "1 :")
    ("MP_LBL_SCUNI"   "Unit:"                                   "وحدة الرسم:")
    ("MP_LBL_FSCL"    "Scale:"                                  "المقياس:")
    ("MSG_PDFREN"     "File exists or is open; saved with auto-number" "الملف موجود مسبقاً أو مفتوح؛ تم الحفظ بترقيم تلقائي")
    ("MSG_PICKTB"     "Select the upper Title Block (Cartouche) in Model Space" "اختر بلوك الكليشة العلوي في الموديل")
    ("MSG_PICKAREA1"  "Specify first corner of the EMPTY drawing area inside Title Block" "حدد الركن الأول للمنطقة الفارغة داخل الكليشة")
    ("MSG_PICKAREA2"  "Specify opposite corner of the EMPTY drawing area" "حدد الركن المقابل للمنطقة الفارغة داخل الكليشة")
    ("MSG_SELPLANS"   "Select the row of plans WITH their upper title texts (window selection)" "حدد صف المخططات السفلية مع الأسماء المكتوبة فوقها (بنافذة واحدة)")
    ("MSG_PICKP1"     "Specify first corner of the plan"        "حدد الركن الأول للمخطط")
    ("MSG_PICKP2"     "Specify opposite corner of the plan"     "حدد الركن المقابل للمخطط")
    ("MSG_PICKTXT"    "Select the title text above this plan (or Enter to type)" "اختر النص المكتوب فوق المخطط (أو Enter للكتابة يدوياً)")
    ("MSG_TYPETXT"    "Enter plan title: "                      "اكتب اسم/عنوان المخطط: ")
    ("MSG_TBNO"       "Normal Block Mode (Click 1 & 2 to use Titleblock + Plans)" "الوضع العادي (اضغط 1 ثم 2 لتركيب كليشة + مخططات بعناوين)")
    ("MSG_TBINFO"     "Titleblock"                              "الكليشة")
    ("MSG_TBAREA"     "Empty Area"                              "المنطقة الفارغة")
    ("MSG_TBPLANS"    "Plans"                                   "المخططات")))

(defun bl2:t (key / pair)
  (setq pair (bl2:assoc-ci key bl2:dict))
  (bl2:str
    (cond ((null pair) key)
          ((= (bl2:aget bl2:opt 'lang) "AR") (caddr pair))
          (T (cadr pair)))))

;;; ============================================================================
;;; 3. Settings, Registry & Presets
;;; ============================================================================

(setq bl2:pos-keys '("NONE" "TC" "TR" "TL" "BC" "BR" "BL" "RC" "LC"))

(defun bl2:reg-read-at (key name fmt / v)
  (setq v (vl-registry-read key name))
  (cond ((null v) nil)
        ((= fmt 'I) (if (numberp v) (fix v) (atoi (bl2:str v))))
        ((= fmt 'R) (if (numberp v) (* 1.0 v) (atof (bl2:str v))))
        ((= fmt 'B) (= (bl2:str v) "1"))
        (T (bl2:str v))))

(defun bl2:reg-read (name fmt)
  (bl2:reg-read-at bl2:reg name fmt))

(defun bl2:reg-val (val)
  (cond ((eq val T) "1")
        ((null val) "0")
        ((= (type val) 'REAL) (rtos val 2 6))
        (T (bl2:str val))))

(defun bl2:reg-write (name val)
  (vl-registry-write bl2:reg name (bl2:reg-val val)))

(defun bl2:default-save-dir ()
  (bl2:dwg-dir))

(defun bl2:load-opt (/ opt)
  (setq opt (list
    ;; Arabic is the default on first run (AutoCAD LOCALE is never "AR")
    (cons 'lang     (bl2:first (list (bl2:reg-read "lang" 'S) "AR")))
    (cons 'block    (bl2:first (list (bl2:reg-read "block" 'S) "")))
    (cons 'sheet    (bl2:first (list (bl2:reg-read "sheet" 'S) "A1")))
    (cons 'orient   (bl2:first (list (bl2:reg-read "orient" 'S) "Auto")))
    (cons 'device   (bl2:first (list (bl2:reg-read "device" 'S) "")))
    (cons 'ctb      (bl2:first (list (bl2:reg-read "ctb" 'S) "")))
    (cons 'margin   (bl2:first (list (bl2:reg-read "margin" 'R) 5.0)))
    (cons 'lw       nil)
    (cons 'trans    nil)
    (cons 'one      nil)
    (cons 'automgr  (if (vl-registry-read bl2:reg "automgr") (bl2:reg-read "automgr" 'B) T))
    (cons 'rtl      (if (vl-registry-read bl2:reg "rtl") (bl2:reg-read "rtl" 'B) T))
    (cons 'nmode    (bl2:first (list (bl2:reg-read "nmode" 'I) 0)))
    (cons 'prefix   (bl2:first (list (bl2:reg-read "prefix" 'S) "E-")))
    (cons 'startnum (bl2:first (list (bl2:reg-read "startnum" 'I) 1)))
    (cons 'digits   (bl2:first (list (bl2:reg-read "digits" 'I) 3)))
    (cons 'attrtag  (bl2:first (list (bl2:reg-read "attrtag" 'S) "")))
    (cons 'pattern  (bl2:first (list (bl2:reg-read "pattern" 'S) "E-001")))
    (cons 'label    nil)
    (cons 'labpos   "NONE")
    (cons 'labsrc   (bl2:first (list (bl2:reg-read "labsrc" 'I) 0)))
    (cons 'labelptn (bl2:first (list (bl2:reg-read "labelptn" 'S) "{name}")))
    (cons 'labelht  (bl2:first (list (bl2:reg-read "labelht" 'R) 3.5)))
    (cons 'style    (bl2:first (list (bl2:reg-read "style" 'S) "Standard")))
    ;; Page 3 (Direct Model Plot - PP) options (v3.9.0 defaults: Save to File=ON, PDF=ON, Single File=ON)
    (cons 'mp_sheet   (bl2:first (list (bl2:reg-read "mp_sheet" 'S) "A3")))
    (cons 'mp_ctb     (bl2:first (list (bl2:reg-read "mp_ctb39" 'S) "*BW*")))
    (cons 'mp_method  (bl2:first (list (bl2:reg-read "mp_method" 'I) 0))) ; 0=Block, 1=Rect, 2=All
    (cons 'mp_layer   (bl2:first (list (bl2:reg-read "mp_layer" 'S) "am-fr")))
    (cons 'mp_copies  (bl2:first (list (bl2:reg-read "mp_copies" 'I) 1)))
    (cons 'mp_orient  (bl2:first (list (bl2:reg-read "mp_orient" 'S) "Auto")))
    (cons 'mp_all     (if (vl-registry-read bl2:reg "mp_all") (bl2:reg-read "mp_all" 'B) nil))
    (cons 'mp_fit     (if (vl-registry-read bl2:reg "mp_fit") (bl2:reg-read "mp_fit" 'B) T))
    (cons 'mp_scsel   (bl2:first (list (bl2:reg-read "mp_scsel" 'S) "1:100")))
    (cons 'mp_scval   (bl2:first (list (bl2:reg-read "mp_scval" 'R) 100.0)))
    (cons 'mp_scunit  (bl2:first (list (bl2:reg-read "mp_scunit" 'S) "m")))
    (cons 'mp_num     (bl2:first (list (bl2:reg-read "mp_num" 'R) 1000.0)))
    (cons 'mp_den     (bl2:first (list (bl2:reg-read "mp_den" 'R) 100.0)))
    (cons 'mp_single  (if (vl-registry-read bl2:reg "mp_single39") (bl2:reg-read "mp_single39" 'B) T))
    (cons 'mp_openpdf (if (vl-registry-read bl2:reg "mp_openpdf39") (bl2:reg-read "mp_openpdf39" 'B) T))
    (cons 'mp_dir     (bl2:first (list (bl2:reg-read "mp_dir" 'S) (bl2:default-save-dir))))
    (cons 'mp_sort    (bl2:first (list (bl2:reg-read "mp_sort" 'I) 0))) ; 0=Normal, 1=LTR, 2=RTL, 3=TTB
    (cons 'fr_sheet   (bl2:first (list (bl2:reg-read "fr_sheet" 'S) "A3")))
    (cons 'fr_scale   (bl2:first (list (bl2:reg-read "fr_scale" 'S) "1:100")))
    (cons 'fr_unit    (bl2:first (list (bl2:reg-read "fr_unit39" 'S) "m")))
    (cons 'fr_orient  (bl2:first (list (bl2:reg-read "fr_orient" 'S) "Landscape")))
    (cons 'fr_type    (bl2:first (list (bl2:reg-read "fr_type39" 'I) 1))) ; 0=Polyline, 1=Block (default Block)
    (cons 'fr_info    (bl2:first (list (bl2:reg-read "fr_info" 'S) "Right"))) ; Right, Left, Bottom, None
    ;; v3.9.2 Titleblock + Plans Composer options (tb_mode always defaults to 0 = Drawn on plans)
    (cons 'tb_mode    0)
    (cons 'tb_tpos    (bl2:first (list (bl2:reg-read "tb_tpos" 'I) 0))) ; 0=Auto, 1=Top, 2=Bottom
    (cons 'tb_place   (bl2:first (list (bl2:reg-read "tb_place" 'I) 0))) ; 0=Layout+VP, 1=MS Over, 2=MS Row
    (cons 'tb_tattr   (bl2:first (list (bl2:reg-read "tb_tattr" 'S) "")))
    (cons 'tb_tmode   (bl2:first (list (bl2:reg-read "tb_tmode" 'I) 1))) ; 0=Full, 1=Replace Part, 2=Pattern
    (cons 'tb_tpart   (bl2:first (list (bl2:reg-read "tb_tpart" 'S) "")))
    (cons 'tb_nattr   (bl2:first (list (bl2:reg-read "tb_nattr" 'S) "")))
    (cons 'tb_nmode   (bl2:first (list (bl2:reg-read "tb_nmode39" 'I) 0))) ; 0=Continue(+1), 1=Pref+Seq, 2=Seq/Tot, 3=Pref+Seq/Tot, 4=Keep
    (cons 'tb_npref   (bl2:first (list (bl2:reg-read "tb_npref" 'S) "")))))
  (if (not (member (bl2:aget opt 'lang) '("EN" "AR")))
    (setq opt (bl2:aset opt 'lang "AR")))
  (if (not (member (bl2:aget opt 'sheet) '("A0" "A1" "A2" "A3" "A4")))
    (setq opt (bl2:aset opt 'sheet "A1")))
  (if (not (member (bl2:aget opt 'mp_sheet) '("A0" "A1" "A2" "A3" "A4")))
    (setq opt (bl2:aset opt 'mp_sheet "A3")))
  (if (not (member (bl2:aget opt 'orient) '("Auto" "Landscape" "Portrait")))
    (setq opt (bl2:aset opt 'orient "Auto")))
  (if (not (member (bl2:aget opt 'mp_orient) '("Auto" "Landscape" "Portrait")))
    (setq opt (bl2:aset opt 'mp_orient "Auto")))
  (if (or (not (numberp (bl2:aget opt 'margin))) (< (bl2:aget opt 'margin) 0.0))
    (setq opt (bl2:aset opt 'margin 5.0)))
  (if (or (not (numberp (bl2:aget opt 'labelht))) (<= (bl2:aget opt 'labelht) 0.0))
    (setq opt (bl2:aset opt 'labelht 3.5)))
  (if (or (not (numberp (bl2:aget opt 'startnum))) (< (bl2:aget opt 'startnum) 1))
    (setq opt (bl2:aset opt 'startnum 1)))
  (if (or (not (numberp (bl2:aget opt 'digits))) (< (bl2:aget opt 'digits) 1) (> (bl2:aget opt 'digits) 4))
    (setq opt (bl2:aset opt 'digits 3)))
  (if (or (not (numberp (bl2:aget opt 'mp_copies))) (< (bl2:aget opt 'mp_copies) 1))
    (setq opt (bl2:aset opt 'mp_copies 1)))
  (if (not (member (bl2:aget opt 'fr_sheet) '("A0" "A1" "A2" "A3" "A4")))
    (setq opt (bl2:aset opt 'fr_sheet "A3")))
  (if (not (member (bl2:aget opt 'fr_unit) '("Auto" "mm" "cm" "m" "inch")))
    (setq opt (bl2:aset opt 'fr_unit "Auto")))
  (if (not (member (bl2:aget opt 'fr_orient) '("Landscape" "Portrait")))
    (setq opt (bl2:aset opt 'fr_orient "Landscape")))
  (if (not (member (bl2:aget opt 'fr_type) '(0 1)))
    (setq opt (bl2:aset opt 'fr_type 1)))
  (if (not (member (bl2:aget opt 'fr_info) '("Right" "Left" "Bottom" "None")))
    (setq opt (bl2:aset opt 'fr_info "Right")))
  (if (not (member (bl2:aget opt 'tb_place) '(0 1 2)))
    (setq opt (bl2:aset opt 'tb_place 0)))
  (if (or (= (bl2:trim (bl2:aget opt 'mp_dir)) "")
          (not (vl-file-directory-p (bl2:aget opt 'mp_dir))))
    (setq opt (bl2:aset opt 'mp_dir (bl2:default-save-dir))))
  opt)

(defun bl2:save-opt (opt / k)
  (foreach k '(lang block sheet orient device ctb margin automgr rtl
               nmode prefix startnum digits attrtag pattern
               labsrc labelptn labelht style
               mp_sheet mp_method mp_layer mp_copies mp_orient
               mp_all mp_fit mp_scsel mp_scval mp_scunit mp_num mp_den
               mp_dir mp_sort fr_sheet fr_scale fr_orient fr_info
               tb_tpos tb_place tb_tattr tb_tmode tb_tpart tb_nattr tb_npref)
    (bl2:reg-write (vl-symbol-name k) (bl2:aget opt k)))
  (bl2:reg-write "mp_ctb39" (bl2:aget opt 'mp_ctb))
  (bl2:reg-write "mp_single39" (bl2:aget opt 'mp_single))
  (bl2:reg-write "mp_openpdf39" (bl2:aget opt 'mp_openpdf))
  (bl2:reg-write "fr_unit39" (bl2:aget opt 'fr_unit))
  (bl2:reg-write "fr_type39" (bl2:aget opt 'fr_type))
  (bl2:reg-write "tb_nmode39" (bl2:aget opt 'tb_nmode))
  T)

;;; --- Named presets (stored under <reg>\Presets\<name>) ----------------------

(setq bl2:key-types
  '((sheet . S) (orient . S) (device . S) (ctb . S) (margin . R)
    (nmode . I) (prefix . S) (startnum . I) (digits . I) (pattern . S)
    (labsrc . I) (labelptn . S) (labelht . R) (style . S)
    (mp_sheet . S) (mp_ctb . S) (mp_method . I) (mp_layer . S)
    (mp_copies . I) (mp_orient . S) (mp_fit . B) (mp_scsel . S)
    (mp_scval . R) (mp_scunit . S) (mp_num . R) (mp_den . R)
    (mp_single . B) (mp_openpdf . B) (mp_sort . I)
    (fr_sheet . S) (fr_scale . S) (fr_unit . S) (fr_orient . S) (fr_type . I) (fr_info . S)))

(defun bl2:preset-key (name)
  (strcat bl2:reg "\\Presets\\" name))

(defun bl2:preset-save (name opt / pk)
  (setq pk (bl2:preset-key name))
  (foreach pr bl2:key-types
    (vl-registry-write pk (vl-symbol-name (car pr)) (bl2:reg-val (bl2:aget opt (car pr)))))
  T)

(defun bl2:preset-load (name opt / pk nm)
  (setq pk (bl2:preset-key name))
  (foreach pr bl2:key-types
    (setq nm (vl-symbol-name (car pr)))
    (if (vl-registry-read pk nm)
      (setq opt (bl2:aset opt (car pr) (bl2:reg-read-at pk nm (cdr pr))))))
  opt)

(defun bl2:preset-names ()
  (vl-registry-descendents (strcat bl2:reg "\\Presets")))

(defun c:BL2PRESET (/ kw nm opt names)
  (initget "Save Load Delete List")
  (setq kw (getkword "\nBL2LA preset [Save/Load/Delete/List] <List>: "))
  (if (null kw) (setq kw "List"))
  (setq names (bl2:preset-names))
  (cond
    ((= kw "List")
     (princ "\nPresets: ")
     (if names
       (foreach n names (princ (strcat "\n  - " n)))
       (princ "(none)")))
    ((= kw "Save")
     (setq nm (getstring T "\nPreset name: "))
     (setq nm (bl2:clean-name nm))
     (if (/= nm "")
       (progn
         (bl2:preset-save nm (bl2:load-opt))
         (princ (strcat "\nPreset saved: " nm)))))
    ((= kw "Load")
     (setq nm (getstring T "\nPreset name: "))
     (setq nm (bl2:clean-name nm))
     (if (and (/= nm "") (member nm names))
       (progn
         (setq opt (bl2:preset-load nm (bl2:load-opt)))
         (bl2:save-opt opt)
         (princ (strcat "\nPreset loaded: " nm " (open BL2LA / PP to use it)")))
       (princ "\nPreset not found.")))
    ((= kw "Delete")
     (setq nm (getstring T "\nPreset name: "))
     (setq nm (bl2:clean-name nm))
     (if (and (/= nm "") (member nm names))
       (progn
         (vl-registry-delete (bl2:preset-key nm))
         (princ (strcat "\nPreset deleted: " nm)))
       (princ "\nPreset not found."))))
  (princ))

;;; ============================================================================
;;; 4. Model Space Block & Rectangle Discovery, Extents & Sorting
;;; ============================================================================

(setq bl2:sheets '(("A0" 1189.0 841.0) ("A1" 841.0 594.0) ("A2" 594.0 420.0)
                   ("A3" 420.0 297.0) ("A4" 297.0 210.0))
      bl2:scales '(("1:100" . 100.0) ("1:50" . 50.0) ("1:200" . 200.0)
                   ("1:20" . 20.0)   ("1:25" . 25.0) ("1:75" . 75.0)
                   ("1:150" . 150.0) ("1:250" . 250.0) ("1:500" . 500.0)
                   ("1:1000" . 1000.0) ("1:1" . 1.0))
      bl2:scale-names '("1:100" "1:50" "1:200" "1:20" "1:25" "1:75" "1:150" "1:250" "1:500" "1:1000" "1:1"))

(defun bl2:scale-val (sname / p)
  (setq p (bl2:assoc-ci sname bl2:scales))
  (if p (cdr p) 100.0))

(defun bl2:sheet-dims (sz)
  (cdr (bl2:assoc-ci sz bl2:sheets)))

(defun bl2:mm-per-unit (doc / u)
  (setq u (bl2:get doc 'Units))
  (if (member u '(1 2)) 25.4 1.0))

(defun bl2:effname (obj / r)
  (setq r (bl2:get obj 'EffectiveName))
  (if (or (null r) (= r "")) (bl2:str (bl2:get obj 'Name)) r))

(defun bl2:bounds (obj / r lo hi x1 y1 x2 y2)
  (setq r (vl-catch-all-apply 'vla-GetBoundingBox (list obj 'lo 'hi)))
  (if (not (vl-catch-all-error-p r))
    (progn
      (setq lo (bl2:arr lo) hi (bl2:arr hi))
      (if (and (listp lo) (listp hi)
               (numberp (car lo)) (numberp (cadr lo))
               (numberp (car hi)) (numberp (cadr hi)))
        (progn
          (setq x1 (car lo) y1 (cadr lo) x2 (car hi) y2 (cadr hi))
          (if (and (> (- x2 x1) 1e-8) (> (- y2 y1) 1e-8))
            (list (list (/ (+ x1 x2) 2.0) (/ (+ y1 y2) 2.0))
                  (- x2 x1) (- y2 y1) (list x1 y1) (list x2 y2))))))))

(defun bl2:attrs (obj / r out)
  (setq r (vl-catch-all-apply 'vla-GetAttributes (list obj)))
  (if (not (vl-catch-all-error-p r))
    (foreach a (bl2:arr r)
      (if (= (type a) 'VLA-OBJECT)
        (setq out (cons (cons (strcase (bl2:str (bl2:get a 'TagString)))
                              (bl2:str (bl2:get a 'TextString)))
                        out)))))
  (reverse out))

(defun bl2:tags (items / out)
  (foreach itm items
    (foreach pair (bl2:aget itm 'attrs)
      (if (not (member (car pair) out))
        (setq out (cons (car pair) out)))))
  (reverse out))

(defun bl2:model-block-names (/ ss i en obj nm names)
  (setq ss (ssget "_X" '((0 . "INSERT") (410 . "Model"))) i 0)
  (if ss
    (repeat (sslength ss)
      (setq en (ssname ss i)
            i (1+ i)
            obj (vlax-ename->vla-object en)
            nm (bl2:effname obj))
      (if (and (/= nm "") (not (bl2:pos (strcase nm) (mapcar 'strcase names))))
        (setq names (cons nm names)))))
  (if names (vl-sort (reverse names) '<) nil))

(defun bl2:layer-names (doc / l nm out)
  (if doc
    (vlax-for l (vla-get-Layers doc)
      (setq nm (if (= (type l) 'STR) l (bl2:str (bl2:get l 'Name))))
      (if (/= nm "") (setq out (cons nm out)))))
  (if out (vl-sort out '<) '("0")))

(defun bl2:ctb-names (doc / lay r out)
  (if doc
    (progn
      (setq lay (vla-get-Layout (vla-get-ModelSpace doc)))
      (vl-catch-all-apply 'vla-RefreshPlotDeviceInfo (list lay))
      (setq r (vl-catch-all-apply 'vla-GetPlotStyleTableNames (list lay)))
      (if (not (vl-catch-all-error-p r))
        (foreach c (bl2:arr r)
          (if (and (= (type c) 'STR) (/= (bl2:trim c) ""))
            (setq out (cons c out)))))))
  (if out (reverse out) '("None" "monochrome.ctb" "acad.ctb")))

;;; Built-in Plot Style presets:
;;;   "*BW*"     -> Black & White (monochrome.ctb)
;;;   "*NOPALE*" -> Clarify Pale Colors (replaces Yellow/Light colors with clear dark colors during plot)
(defun bl2:ctb-value-list ()
  (append '("*BW*" "*NOPALE*") bl2:ctblist))

(defun bl2:ctb-display-list ()
  (append (list (bl2:t "CTB_BW") (bl2:t "CTB_NOPALE")) bl2:ctblist))

;;; Return all Plot Style folders from semicolon-separated PrinterStyleSheetDir
;;; plus ROAMABLEROOTPREFIX\Plotters\Plot Styles.
(defun bl2:ps-dirs (/ raw p item roam out)
  (setq raw (bl2:str (getenv "PrinterStyleSheetDir")))
  (while (/= (bl2:trim raw) "")
    (if (setq p (vl-string-search ";" raw))
      (setq item (substr raw 1 p)
            raw (substr raw (+ p 2)))
      (setq item raw
            raw ""))
    (setq item (bl2:trim item))
    (while (and (> (strlen item) 3) (member (substr item (strlen item) 1) '("\\" "/")))
      (setq item (substr item 1 (1- (strlen item)))))
    (if (and (/= item "") (vl-file-directory-p item) (not (bl2:pos-ci item out)))
      (setq out (cons item out))))
  (setq roam (bl2:trim (bl2:str (bl2:getvar "ROAMABLEROOTPREFIX"))))
  (while (and (> (strlen roam) 3) (member (substr roam (strlen roam) 1) '("\\" "/")))
    (setq roam (substr roam 1 (1- (strlen roam)))))
  (if (/= roam "")
    (foreach sub '("\\Plotters\\Plot Styles" "\\Plot Styles")
      (if (and (vl-file-directory-p (strcat roam sub))
               (not (bl2:pos-ci (strcat roam sub) out)))
        (setq out (cons (strcat roam sub) out)))))
  (reverse out))

;;; Find the full existing path of a .ctb/.stb file across all Plot Style folders
(defun bl2:find-ctb-path (fn / dirs hit cand)
  (setq fn (bl2:trim (bl2:str fn)))
  (if (/= fn "")
    (progn
      (setq dirs (bl2:ps-dirs))
      (foreach d dirs
        (if (null hit)
          (progn
            (setq cand (strcat d "\\" fn))
            (if (findfile cand)
              (setq hit (findfile cand))))))
      (if (null hit)
        (setq hit (findfile fn)))))
  hit)

;;; Ensure a real, editable `NoPale.ctb` exists in a writable Plot Styles folder
;;; (cloned from acad.ctb or any existing .ctb in the user's installation)
(defun bl2:ensure-nopale-ctb (/ existing dirs wdir src dest cands)
  (setq existing (bl2:find-ctb-path "NoPale.ctb"))
  (if existing
    existing
    (progn
      (setq dirs (bl2:ps-dirs)
            ;; Prefer the Roaming user folder (last in PrinterStyleSheetDir) as writable target
            wdir (if dirs (last dirs) (bl2:ps-dir))
            cands (append
                    (list "acad.ctb" "Aec Standard Color.ctb" "ACA.ctb" "grayscale.ctb" "monochrome.ctb")
                    bl2:ctblist))
      (foreach c cands
        (if (and (null src) (= (type c) 'STR) (wcmatch (strcase c) "*.CTB"))
          (setq src (bl2:find-ctb-path c))))
      (if (and src wdir)
        (progn
          (setq dest (strcat wdir "\\NoPale.ctb"))
          (vl-catch-all-apply 'vl-file-copy (list src dest))
          (if (findfile dest)
            (progn
              (if (not (bl2:pos-ci "NoPale.ctb" bl2:ctblist))
                (setq bl2:ctblist (cons "NoPale.ctb" bl2:ctblist)))
              (findfile dest))
            src))
        src))))

(defun bl2:resolve-ctb-file (ctbval / u p)
  (setq u (strcase (bl2:trim (bl2:str ctbval))))
  (cond
    ((or (= u "*BW*") (= u "BW"))
     (bl2:first (list (bl2:match-dev "MONOCHROME.CTB" bl2:ctblist) "monochrome.ctb")))
    ((= u "*NOPALE*")
     (setq p (bl2:ensure-nopale-ctb))
     (if p
       (strcat (vl-filename-base p) (vl-filename-extension p))
       (bl2:first (list (bl2:match-dev "ACAD.CTB" bl2:ctblist)
                        (car bl2:ctblist)
                        "monochrome.ctb"))))
    (T (bl2:str ctbval))))

(defun bl2:nopale-p (ctbval)
  (= (strcase (bl2:trim ctbval)) "*NOPALE*"))

;;; Map pale/faint AutoCAD ACI colors (Yellow 2, Light Cyan 4, Light Green 3,
;;; Light Grey 9/253/254/255, and pastel odd/light tints in 10..249) to clear dark colors
(defun bl2:clarify-aci (col / base remd)
  (if (not (numberp col))
    nil
    (cond
      ((= col 2) 42)               ; Yellow -> Deep Dark Gold/Brown
      ((= col 3) 96)               ; Bright Green -> Dark Forest Green
      ((= col 4) 144)              ; Light Cyan -> Deep Teal-Blue
      ((= col 6) 214)              ; Light Magenta -> Deep Purple
      ((member col '(9 253 254 255)) 251) ; Very Light Grey -> Clear Dark Grey
      ((and (>= col 50) (<= col 59)) 42)  ; Light Yellow shades -> Dark Gold/Brown
      ((and (>= col 10) (<= col 249))
       (setq base (* 10 (/ col 10))
             remd (rem col 10))
       (cond
         ((member remd '(0 2)) (+ base 4)) ; Bright/light -> Dark shade of same hue
         ((member remd '(1 3)) (+ base 6)) ; Pastel pale tint -> Deep shade of same hue
         (T nil)))
      (T nil))))

;;; Temporarily replace pale colors on Layers & Model/Paper entities before plotting;
;;; returns a restore state `(list layer-Saves ent-saves)`.
(defun bl2:apply-nopale (doc / l lcol newc lsaves ss i en ed c pair esaves)
  (if doc
    (progn
      (vlax-for l (vla-get-Layers doc)
        (setq lcol (bl2:get l 'Color)
              newc (bl2:clarify-aci lcol))
        (if (and newc (/= newc lcol))
          (if (bl2:put l 'Color newc)
            (setq lsaves (cons (cons l lcol) lsaves)))))
      (setq ss (ssget "_X" '((-4 . "<OR")
                               (62 . 2) (62 . 3) (62 . 4) (62 . 6) (62 . 9)
                               (-4 . "<AND") (-4 . ">=") (62 . 10) (-4 . "<=") (62 . 255) (-4 . "AND>")
                             (-4 . "OR>"))))
      (if ss
        (progn
          (setq i 0)
          (repeat (sslength ss)
            (setq en (ssname ss i)
                  i (1+ i)
                  ed (entget en)
                  pair (assoc 62 ed)
                  c (if pair (cdr pair) nil)
                  newc (if c (bl2:clarify-aci c) nil))
            (if (and newc (/= newc c))
              (progn
                (entmod (subst (cons 62 newc) pair ed))
                (setq esaves (cons (cons en c) esaves)))))))))
  (setq bl2:s-nopale (list lsaves esaves))
  bl2:s-nopale)

(defun bl2:restore-nopale (/ lsaves esaves ed pair)
  (if bl2:s-nopale
    (progn
      (setq lsaves (car bl2:s-nopale)
            esaves (cadr bl2:s-nopale))
      (foreach p lsaves
        (bl2:put (car p) 'Color (cdr p)))
      (foreach p esaves
        (setq ed (entget (car p)))
        (if ed
          (progn
            (setq pair (assoc 62 ed))
            (if pair
              (entmod (subst (cons 62 (cdr p)) pair ed))))))
      (setq bl2:s-nopale nil))))

;;; Rotated block frames: returns (true-width true-height rotation) when the
;;; block is rotated by an angle that is NOT a multiple of 90 degrees, else nil.
;;; The true size is measured on a temporary copy rotated back to 0.
(defun bl2:rot-info (obj / rot m q cp ip r tb out)
  (setq rot (bl2:get obj 'Rotation)
        q (/ pi 2.0))
  (if (numberp rot)
    (progn
      (setq m (rem (abs rot) q))
      (if (and (> m 1e-4) (> (- q m) 1e-4))
        (progn
          (setq ip (bl2:get obj 'InsertionPoint)
                cp (vl-catch-all-apply 'vla-Copy (list obj)))
          (if (and cp (not (vl-catch-all-error-p cp)))
            (progn
              (setq r (vl-catch-all-apply 'vla-Rotate (list cp ip (- rot))))
              (if (not (vl-catch-all-error-p r))
                (setq tb (bl2:bounds cp)))
              (vl-catch-all-apply 'vla-Delete (list cp))
              (if tb (setq out (list (cadr tb) (caddr tb) rot))))))))
    nil)
  out)

(defun bl2:collect (blkname / ss i en obj nm b items bad ri)
  (setq ss (ssget "_X" '((0 . "INSERT") (410 . "Model"))) i 0 bad 0)
  (if ss
    (repeat (sslength ss)
      (setq en (ssname ss i)
            i (1+ i)
            obj (vlax-ename->vla-object en)
            nm (bl2:effname obj))
      (if (= (strcase nm) (strcase (bl2:str blkname)))
        (if (setq b (bl2:bounds obj))
          (progn
            (setq ri (bl2:rot-info obj))
            (if ri
              ;; keep the centre of the rotated box, use the true frame size
              (setq b (list (car b) (car ri) (cadr ri)
                            (list (- (caar b) (/ (car ri) 2.0)) (- (cadar b) (/ (cadr ri) 2.0)))
                            (list (+ (caar b) (/ (car ri) 2.0)) (+ (cadar b) (/ (cadr ri) 2.0))))))
            (setq items (cons (list (cons 'obj obj)
                                    (cons 'handle (bl2:str (bl2:get obj 'Handle)))
                                    (cons 'bounds b)
                                    (cons 'twist (if ri (caddr ri) 0.0))
                                    (cons 'attrs (bl2:attrs obj))
                                    (cons 'block nm)
                                    (cons 'name "")
                                    (cons 'seq 1))
                              items)))
          (setq bad (1+ bad))))))
  (list (reverse items) bad))

(defun bl2:order (items rtl / hsum tol)
  (if (null items)
    nil
    (progn
      (setq hsum 0.0)
      (foreach itm items (setq hsum (+ hsum (caddr (bl2:aget itm 'bounds)))))
      (setq tol (max 1e-6 (* 0.04 (/ hsum (max 1 (length items))))))
      (vl-sort items
        (function
          (lambda (a b / ba bb ca cb ya yb)
            (setq ba (bl2:aget a 'bounds) bb (bl2:aget b 'bounds)
                  ca (car ba) cb (car bb)
                  ya (cadr ca) yb (cadr cb))
            (if (> (abs (- ya yb)) tol)
              (> ya yb)
              (cond
                ((not (equal (car ca) (car cb) 1e-9))
                 (if rtl (> (car ca) (car cb)) (< (car ca) (car cb))))
                ((not (equal ya yb 1e-9)) (> ya yb))
                (T (< (bl2:str (bl2:aget a 'handle))
                                    (bl2:str (bl2:aget b 'handle))))))))))))

;;; ============================================================================
;;; 5. Guided Naming Builder, Pattern Parsing & Layout Naming
;;; ============================================================================

(defun bl2:build-pattern (opt / mode pref start digs tag numstr)
  (setq mode (bl2:first (list (bl2:aget opt 'nmode) 0))
        pref (bl2:str (bl2:aget opt 'prefix))
        start (max 1 (bl2:first (list (bl2:aget opt 'startnum) 1)))
        digs (max 1 (bl2:first (list (bl2:aget opt 'digits) 3)))
        tag (bl2:trim (bl2:aget opt 'attrtag))
        numstr (bl2:pad start digs))
  (cond
    ((= mode 0) (strcat pref numstr))
    ((= mode 1) (if (/= tag "") (strcat "{" tag "}") (strcat pref numstr)))
    ((= mode 2) (if (/= tag "") (strcat "{" tag "}" pref "{n" (itoa digs) "}") (strcat pref numstr)))
    ((= mode 3) (strcat "{block}" pref "{n" (itoa digs) "}"))
    ((= mode 5) "{title}")
    ((= mode 6) (strcat "{title}" pref "{n" (itoa digs) "}"))
    ((= mode 7) (if (/= tag "") (strcat "{" tag "}") (strcat pref numstr)))
    (T (bl2:str (bl2:aget opt 'pattern)))))

(defun bl2:build-label-pattern (opt / lsrc tag)
  (setq lsrc (bl2:first (list (bl2:aget opt 'labsrc) 0))
        tag (bl2:trim (bl2:aget opt 'attrtag)))
  (cond
    ((= lsrc 0) "{name}")
    ((= lsrc 1) "{block} - {name}")
    ((= lsrc 2) (if (/= tag "") (strcat "{" tag "}") "{name}"))
    ((= lsrc 4) "{title}")
    (T (bl2:str (bl2:aget opt 'labelptn)))))

(defun bl2:token (inner / u)
  (setq u (strcase (bl2:trim inner)))
  (cond
    ((= u "") nil)
    ((= u "N") (list 'order 0))
    ((and (> (strlen u) 1) (= (substr u 1 1) "N") (bl2:digits-p (substr u 2)))
     (list 'order (atoi (substr u 2))))
    ((= u "BLOCK") (list 'tblock 0))
    ((= u "NAME") (list 'tname 0))
    ((= u "TITLE") (list 'ttitle 0))
    (T (list 'attr (bl2:trim inner)))))

(defun bl2:parse (pat / n i ch buf steps close inner tok)
  (setq pat (bl2:str pat) n (strlen pat) i 1 buf "")
  (while (<= i n)
    (setq ch (substr pat i 1))
    (if (= ch "{")
      (progn
        (setq close (vl-string-search "}" (substr pat (1+ i))))
        (if close
          (progn
            (if (/= buf "") (setq steps (cons buf steps) buf ""))
            (setq inner (substr pat (+ i 1) close)
                  i (+ i close 2)
                  tok (bl2:token inner))
            (if tok (setq steps (cons tok steps))))
          (setq buf (strcat buf ch) i (1+ i))))
      (setq buf (strcat buf ch) i (1+ i))))
  (if (/= buf "") (setq steps (cons buf steps)))
  (reverse steps))

(defun bl2:digitrun (s / i n ch cur startpos best)
  (setq i 1 n (strlen s) cur "" startpos 1)
  (while (<= i (1+ n))
    (setq ch (if (<= i n) (substr s i 1) " "))
    (if (bl2:digits-p ch)
      (progn
        (if (= cur "") (setq startpos i))
        (setq cur (strcat cur ch)))
      (progn
        (if (and (/= cur "") (or (null best) (> (strlen cur) (cadr best))))
          (setq best (list (atoi cur) (strlen cur) startpos)))
        (setq cur "")))
    (setq i (1+ i)))
  best)

(defun bl2:seed (steps defstart defdigs / digits start run)
  (setq digits (if (and (numberp defdigs) (> defdigs 0)) defdigs 0)
        start (if (and (numberp defstart) (> defstart 0)) defstart 1))
  (foreach st steps
    (cond
      ((= (type st) 'STR)
       (setq run (bl2:digitrun st))
       (if run
         (progn
           (if (> (car run) 0) (setq start (car run)))
           (setq digits (cadr run)))))
      ((= (car st) 'order)
       (if (> (cadr st) 0) (setq digits (cadr st))))))
  (list start (max 1 digits)))

;;; Illegal layout-name characters: < > / \ " : ; ? * | = , `
(defun bl2:clean-name (s / i n ch out)
  (setq s (vl-string-translate "<>/\\\":;?*|=,`" "_____________" (bl2:str s))
        n (strlen s) i 1 out "")
  (while (<= i n)
    (setq ch (substr s i 1))
    (if (not (and (= ch " ") (or (= out "") (= (substr out (strlen out) 1) " "))))
      (setq out (strcat out ch)))
    (setq i (1+ i)))
  (setq out (vl-string-trim " ." out))
  (if (> (strlen out) 250) (substr out 1 250) out))

(defun bl2:pat-eval (pat itm num digits / steps padw hasorder replaced run s tok val)
  (setq steps (bl2:parse pat)
        padw (if (and (numberp digits) (> digits 0)) digits 1)
        s "")
  (foreach st steps
    (if (and (listp st) (= (car st) 'order)) (setq hasorder T)))
  (foreach st steps
    (if (= (type st) 'STR)
      (if (and (not hasorder) (not replaced) (setq run (bl2:digitrun st)))
        (setq replaced T
              s (strcat s (substr st 1 (1- (caddr run)))
                        (bl2:pad num (max padw (cadr run)))
                        (substr st (+ (caddr run) (cadr run)))))
        (setq s (strcat s st)))
      (progn
        (setq tok (car st)
              val (cond
                    ((= tok 'order)  (bl2:pad num (max padw (cadr st))))
                    ((= tok 'tblock) (bl2:str (bl2:aget itm 'block)))
                    ((= tok 'tname)  (bl2:str (bl2:aget itm 'name)))
                    ((= tok 'ttitle) (bl2:str (bl2:first (list (bl2:aget itm 'plan_title)
                                                               (cdr (bl2:assoc-ci "TITLE" (bl2:aget itm 'attrs)))
                                                               (bl2:aget itm 'name)))))
                    ((= tok 'attr)   (bl2:str (cdr (bl2:assoc-ci (cadr st) (bl2:aget itm 'attrs)))))
                    (T "")))
        (setq s (strcat s val)))))
  (bl2:trim s))

(defun bl2:existing-layouts (doc / o out)
  (if doc
    (vlax-for o (vla-get-Layouts doc)
      (if (/= (strcase (vla-get-Name o)) "MODEL")
        (setq out (cons (vla-get-Name o) out)))))
  out)

(defun bl2:name-all (items pattern overrides existing defstart defdigs / steps seed start digits
                     num n used hdl ov nm curseq run)
  (setq steps (bl2:parse pattern)
        seed (bl2:seed steps defstart defdigs)
        start (car seed)
        digits (cadr seed)
        num start
        n 0
        used (mapcar (function (lambda (s) (strcase (bl2:str s)))) existing))
  (foreach itm items
    (setq hdl (bl2:str (bl2:aget itm 'handle))
          ov (if overrides (cdr (bl2:assoc-ci hdl overrides)) nil))
    (if (and ov (= (type ov) 'STR) (/= (bl2:trim ov) ""))
      (setq nm (bl2:clean-name ov)
            curseq (+ start n))
      (progn
        (setq curseq num
              nm (bl2:clean-name (bl2:pat-eval pattern itm num digits)))
        (if (and (= (bl2:aget bl2:opt 'nmode) 7) (setq run (bl2:digitrun nm)))
          (setq nm (bl2:clean-name
                     (strcat (substr nm 1 (1- (caddr run)))
                             (bl2:pad (+ (car run) (1+ n)) (cadr run))
                             (substr nm (+ (caddr run) (cadr run)))))))
        (setq num (1+ num))))
    (if (= nm "") (setq nm (strcat "Layout-" (itoa (1+ n)))))
    (while (member (strcase nm) used)
      (setq nm (strcat (bl2:clean-name nm) "-" (itoa (1+ n)))))
    (setq used (cons (strcase nm) used)
          itm (bl2:aset (bl2:aset itm 'name nm) 'seq curseq)
          items (bl2:list-replace items n itm)
          n (1+ n)))
  items)

;;; ============================================================================
;;; 5B. Titleblock (الكليشة) + Plans & Upper Titles Composer Engine
;;; ============================================================================

;;; Strip MTEXT formatting codes (\f...;, \H...;, \C...;, \P, { }) to plain text
(defun bl2:clean-mtext (s / i n ch ch2 sc out)
  (setq s (bl2:str s) n (strlen s) i 1 out "")
  (while (<= i n)
    (setq ch (substr s i 1))
    (cond
      ((and (= ch "\\") (< i n))
       (setq ch2 (substr s (1+ i) 1))
       (cond
         ((member ch2 '("P" "p" "N" "n" "~"))
          (setq out (strcat out " ") i (+ i 2)))
         ((member ch2 '("L" "l" "O" "o" "K" "k"))
          (setq i (+ i 2)))
         ((member ch2 '("\\" "{" "}"))
          (setq out (strcat out ch2) i (+ i 2)))
         ((member (strcase ch2) '("A" "C" "F" "H" "Q" "T" "W" "S"))
          (setq sc (vl-string-search ";" s (1+ i)))
          (if sc
            (setq i (+ sc 2))
            (setq i (+ i 2))))
         (T (setq i (+ i 2)))))
      ((or (= ch "{") (= ch "}"))
       (setq i (1+ i)))
      (T
       (setq out (strcat out ch) i (1+ i)))))
  (bl2:trim out))

;;; Extract full text string from TEXT or MTEXT entity
(defun bl2:entity-text (en obj / ed s p)
  (setq s (bl2:str (bl2:get obj 'TextString)))
  (if (= s "")
    (progn
      (setq ed (entget en))
      (foreach p ed
        (if (member (car p) '(1 3))
          (setq s (strcat s (bl2:str (cdr p))))))))
  (bl2:clean-mtext s))

;;; True when Titleblock + Plans Composer mode is active
(defun bl2:tb-active-p ()
  (and (= (bl2:first (list (bl2:aget bl2:opt 'tb_mode) 0)) 1)
       bl2:tb-obj
       bl2:tb-bounds
       bl2:tb-rel
       bl2:tb-plans))

;;; Replace a substring `part` inside `orig` with `newtxt` (case-insensitive).
;;; If `part` is empty, replaces the segment after the last " - " / "-" / "/" / ":",
;;; or appends " - <newtxt>" when no separator exists.
(defun bl2:replace-attr-part (orig part newtxt / pos i ch seppos)
  (setq orig (bl2:trim orig)
        part (bl2:trim part)
        newtxt (bl2:trim newtxt))
  (cond
    ((= orig "") newtxt)
    ((= newtxt "") orig)
    ((and (/= part "")
          (setq pos (vl-string-search (strcase part) (strcase orig))))
     (strcat (substr orig 1 pos)
             newtxt
             (substr orig (+ pos (strlen part) 1))))
    ((/= part "")
     (strcat orig " - " newtxt))
    (T
     (setq i (strlen orig) seppos nil)
     (while (and (> i 1) (null seppos))
       (setq ch (substr orig i 1))
       (if (member ch '("-" "/" ":"))
         (setq seppos i))
       (setq i (1- i)))
     (if seppos
       (strcat (bl2:trim (substr orig 1 (1- seppos))) " - " newtxt)
       (strcat orig " - " newtxt)))))

;;; Evaluate Title Attribute value for a plan item
(defun bl2:eval-tb-title-attr (opt orig ptitle seq tot / tmode tpart s)
  (setq tmode (bl2:first (list (bl2:aget opt 'tb_tmode) 1))
        tpart (bl2:str (bl2:aget opt 'tb_tpart))
        ptitle (bl2:trim ptitle))
  (cond
    ((= tmode 0) ptitle)
    ((= tmode 1) (bl2:replace-attr-part orig tpart ptitle))
    (T
     (if (= (bl2:trim tpart) "")
       (if (/= (bl2:trim orig) "") (strcat (bl2:trim orig) " - " ptitle) ptitle)
       (if (vl-string-search "{TITLE}" (strcase tpart))
         (progn
           (setq s (bl2:replace-attr-part tpart "{title}" ptitle)
                 s (bl2:replace-attr-part s "{old}" orig)
                 s (bl2:replace-attr-part s "{n}" (bl2:pad seq (bl2:aget opt 'digits))))
           s)
         (strcat (bl2:trim tpart) " " ptitle))))))

;;; Evaluate Numbering Attribute value for sheet `seq` of `tot`
;;; Mode 0 (Default): Continue series from current attribute number (+1, +2, ...)
(defun bl2:eval-tb-num-attr (opt orig seq tot / nmode npref digs nstr totstr run)
  (setq nmode (bl2:first (list (bl2:aget opt 'tb_nmode) 0))
        npref (bl2:str (bl2:aget opt 'tb_npref))
        digs (max 1 (bl2:first (list (bl2:aget opt 'digits) 2)))
        nstr (bl2:pad seq digs)
        totstr (bl2:pad tot digs)
        run (bl2:digitrun (bl2:str orig)))
  (cond
    ;; 0: Continue Series (+1 to the number currently in the attribute for sheet 1, +2 for sheet 2, ...)
    ((= nmode 0)
     (if run
       (strcat (substr orig 1 (1- (caddr run)))
               (bl2:pad (+ (car run) seq) (cadr run))
               (substr orig (+ (caddr run) (cadr run))))
       (strcat npref (bl2:pad seq digs))))
    ;; 1: Prefix + Sequential Number
    ((= nmode 1) (strcat npref nstr))
    ;; 2: Number / Total
    ((= nmode 2) (strcat nstr "/" totstr))
    ;; 3: Prefix + Number / Total
    ((= nmode 3) (strcat npref nstr "/" totstr))
    ;; 4: Replace digits in original attribute starting from seq
    (T
     (if run
       (strcat (substr orig 1 (1- (caddr run)))
               (bl2:pad seq (max digs (cadr run)))
               (substr orig (+ (caddr run) (cadr run))))
       (strcat (bl2:str orig) nstr)))))

;;; Update an attribute on `blkobj` by tag name (case-insensitive)
(defun bl2:set-block-attr (blkobj tag newval / r utag hit)
  (if (and blkobj tag (/= (bl2:trim tag) "") (/= (bl2:trim tag) "-"))
    (progn
      (setq utag (strcase (bl2:trim tag))
            r (vl-catch-all-apply 'vla-GetAttributes (list blkobj)))
      (if (not (vl-catch-all-error-p r))
        (foreach a (bl2:arr r)
          (if (and (= (type a) 'VLA-OBJECT)
                   (= (strcase (bl2:str (bl2:get a 'TagString))) utag))
            (progn
              (bl2:put a 'TextString (bl2:str newval))
              (vl-catch-all-apply 'vla-Update (list a))
              (setq hit T)))))
      (if hit (vl-catch-all-apply 'vla-Update (list blkobj)))))
  hit)

;;; Detect individual plans and their title texts (Above or Below) from a window selection `ss`
(defun bl2:detect-plans-from-ss (ss / i en ed typ obj b cx cy bw bh pmin pmax
                                 ax1 ay1 ax2 ay2 aw ah ents txts vlines hlines
                                 tpos maxth_top maxth_bot use_bot maxth
                                 cands sorted cols k n ccur cprev cnext
                                 xleft xright ybound bestvx bestvy px1 py1 px2 py2
                                 eb ecx ecy ebw ebh epmin epmax tstr out idx)
  (if (null ss)
    nil
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq en (ssname ss i)
              i (1+ i)
              ed (entget en)
              typ (strcase (bl2:str (cdr (assoc 0 ed))))
              obj (vl-catch-all-apply 'vlax-ename->vla-object (list en)))
        (if (and obj (not (vl-catch-all-error-p obj)) (setq b (bl2:bounds obj)))
          (progn
            (setq cx (caar b) cy (cadar b) bw (cadr b) bh (caddr b)
                  pmin (nth 3 b) pmax (nth 4 b)
                  ax1 (if ax1 (min ax1 (car pmin)) (car pmin))
                  ay1 (if ay1 (min ay1 (cadr pmin)) (cadr pmin))
                  ax2 (if ax2 (max ax2 (car pmax)) (car pmax))
                  ay2 (if ay2 (max ay2 (cadr pmax)) (cadr pmax))
                  ents (cons (list en obj typ b) ents))
            (if (member typ '("TEXT" "MTEXT"))
              (progn
                (setq tstr (bl2:entity-text en obj))
                (if (/= tstr "")
                  (setq txts (cons (list cx cy bw bh pmin pmax tstr en) txts)))))
            (if (and (= typ "LINE") (< bw 1e-2) (> bh 1e-2))
              (setq vlines (cons (list cx bh (cadr pmin) (cadr pmax)) vlines)))
            (if (and (= typ "LINE") (< bh 1e-2) (> bw 1e-2))
              (setq hlines (cons (list cy bw (car pmin) (car pmax)) hlines))))))
      (if (or (null ax1) (null txts))
        nil
        (progn
          (setq aw (max 1e-4 (- ax2 ax1))
                ah (max 1e-4 (- ay2 ay1))
                tpos (bl2:first (list (bl2:aget bl2:opt 'tb_tpos) 0))
                maxth_top 0.0
                maxth_bot 0.0)
          ;; 1. Measure maximum text height in the Top 42% band and Bottom 42% band
          (foreach tx txts
            (if (or (> (strlen (nth 6 tx)) 1) (not (bl2:digits-p (nth 6 tx))))
              (progn
                (if (>= (nth 1 tx) (+ ay1 (* 0.58 ah)))
                  (setq maxth_top (max maxth_top (nth 3 tx))))
                (if (<= (nth 1 tx) (+ ay1 (* 0.42 ah)))
                  (setq maxth_bot (max maxth_bot (nth 3 tx)))))))
          (setq use_bot (cond ((= tpos 1) nil)
                              ((= tpos 2) T)
                              ((and (> maxth_bot 0.0) (<= maxth_top 0.0)) T)
                              ((> maxth_bot (* 1.08 maxth_top)) T)
                              (T nil))
                maxth (if use_bot maxth_bot maxth_top))
          (if (<= maxth 0.0)
            (foreach tx txts (setq maxth (max maxth (nth 3 tx)))))
          ;; 2. Filter header/footer title candidates from the active band (Top or Bottom)
          (foreach tx txts
            (if (and (if use_bot
                       (<= (nth 1 tx) (+ ay1 (* 0.42 ah)))
                       (>= (nth 1 tx) (+ ay1 (* 0.58 ah))))
                     (>= (nth 3 tx) (* 0.38 maxth))
                     (or (> (strlen (nth 6 tx)) 1) (not (bl2:digits-p (nth 6 tx)))))
              (setq cands (cons tx cands))))
          ;; Sort candidates left-to-right by X
          (setq sorted (vl-sort cands '(lambda (a b) (< (car a) (car b)))))
          ;; Merge multi-word/two-line titles sitting in the same column header
          (foreach tx sorted
            (if (and cols (< (abs (- (car tx) (caar cols))) (* 3.0 maxth)))
              (setq cols (cons (list (/ (+ (caar cols) (car tx)) 2.0)
                                     (min (cadar cols) (cadr tx))
                                     (max (nth 2 (car cols)) (nth 2 tx))
                                     (max (nth 3 (car cols)) (nth 3 tx))
                                     (nth 4 (car cols))
                                     (nth 5 (car cols))
                                     (strcat (nth 6 (car cols)) " " (nth 6 tx))
                                     (nth 7 (car cols)))
                               (cdr cols)))
              (setq cols (cons tx cols))))
          (setq cols (reverse cols)
                n (length cols)
                k 0
                idx 0)
          ;; 3. For each column header, compute column slice [xleft..xright] & plan bounds below header
          (while (< k n)
            (setq ccur (nth k cols)
                  cprev (if (> k 0) (nth (1- k) cols) nil)
                  cnext (if (< (1+ k) n) (nth (1+ k) cols) nil)
                  cx (nth 0 ccur)
                  cy (nth 1 ccur)
                  tstr (nth 6 ccur))
            ;; Left boundary of column k
            (if cprev
              (progn
                (setq xleft (/ (+ (nth 0 cprev) cx) 2.0)
                      bestvx nil)
                (foreach vl vlines
                  (if (and (> (car vl) (nth 0 cprev))
                           (< (car vl) cx)
                           (> (cadr vl) (* 0.35 ah))
                           (or (null bestvx) (< (abs (- (car vl) xleft)) (abs (- bestvx xleft)))))
                    (setq bestvx (car vl))))
                (if bestvx (setq xleft bestvx)))
              (setq xleft ax1))
            ;; Right boundary of column k
            (if cnext
              (progn
                (setq xright (/ (+ cx (nth 0 cnext)) 2.0)
                      bestvx nil)
                (foreach vl vlines
                  (if (and (> (car vl) cx)
                           (< (car vl) (nth 0 cnext))
                           (> (cadr vl) (* 0.35 ah))
                           (or (null bestvx) (< (abs (- (car vl) xright)) (abs (- bestvx xright)))))
                    (setq bestvx (car vl))))
                (if bestvx (setq xright bestvx)))
              (setq xright ax2))
            ;; Plan vertical boundary (below Top header, or above Bottom footer)
            (if use_bot
              (progn
                (setq ybound (cadr (nth 5 ccur))
                      bestvy nil)
                (foreach hl hlines
                  (if (and (> (car hl) ybound)
                           (< (car hl) (+ ybound (* 0.22 ah)))
                           (<= (caddr hl) cx)
                           (>= (cadddr hl) cx)
                           (or (null bestvy) (< (car hl) bestvy)))
                    (setq bestvy (car hl))))
                (if bestvy (setq ybound bestvy)))
              (progn
                (setq ybound (cadr (nth 4 ccur))
                      bestvy nil)
                (foreach hl hlines
                  (if (and (< (car hl) ybound)
                           (> (car hl) (- ybound (* 0.22 ah)))
                           (<= (caddr hl) cx)
                           (>= (cadddr hl) cx)
                           (or (null bestvy) (> (car hl) bestvy)))
                    (setq bestvy (car hl))))
                (if bestvy (setq ybound bestvy))))
            ;; Measure tight bounding box of plan entities inside [xleft..xright]
            (setq px1 nil py1 nil px2 nil py2 nil)
            (foreach e ents
              (setq eb (nth 3 e)
                    ecx (caar eb) ecy (cadar eb)
                    ebw (cadr eb) ebh (caddr eb)
                    epmin (nth 3 eb) epmax (nth 4 eb))
              (if (and (> ecx (+ xleft (* 0.01 (- xright xleft))))
                       (< ecx (- xright (* 0.01 (- xright xleft))))
                       (if use_bot
                         (> ecy (+ ybound (* 0.01 ah)))
                         (< ecy (- ybound (* 0.01 ah))))
                       (<= ebw (* 1.05 (- xright xleft)))
                       (<= ebh (* 0.92 ah))
                       (not (and (< ebw (* 0.01 (- xright xleft))) (> ebh (* 0.50 ah)))))
                (setq px1 (if px1 (min px1 (car epmin)) (car epmin))
                      py1 (if py1 (min py1 (cadr epmin)) (cadr epmin))
                      px2 (if px2 (max px2 (car epmax)) (car epmax))
                      py2 (if py2 (max py2 (cadr epmax)) (cadr epmax)))))
            ;; Fallback to cell box if no sub-entities were measured
            (if (or (null px1) (<= (- px2 px1) 1e-4) (<= (- py2 py1) 1e-4))
              (setq px1 xleft
                    px2 xright
                    py1 (if use_bot ybound ay1)
                    py2 (if use_bot ay2 ybound)))
            (setq idx (1+ idx)
                  b (list (list (/ (+ px1 px2) 2.0) (/ (+ py1 py2) 2.0))
                          (- px2 px1) (- py2 py1)
                          (list px1 py1) (list px2 py2))
                  out (cons (list (cons 'obj (nth 1 ccur))
                                  (cons 'handle (strcat "PLAN_" (bl2:pad idx 3)))
                                  (cons 'bounds b)
                                  (cons 'twist 0.0)
                                  (cons 'plan_title tstr)
                                  (cons 'attrs (append (list (cons "TITLE" tstr)) bl2:tb-attrs))
                                  (cons 'block (if bl2:tb-name bl2:tb-name "PLAN"))
                                  (cons 'name tstr)
                                  (cons 'seq idx))
                            out)
                  k (1+ k)))
          (reverse out))))))

;;; ============================================================================
;;; 6. Smart Plotter Priority, Exact Media Matching & Fitted Layout Creation
;;; ============================================================================

(defun bl2:devices (doc / lay raw out)
  (if doc
    (progn
      (setq lay (vla-get-Layout (vla-get-ModelSpace doc)))
      (vl-catch-all-apply 'vla-RefreshPlotDeviceInfo (list lay))
      (setq raw (vl-catch-all-apply 'vla-GetPlotDeviceNames (list lay)))
      (if (not (vl-catch-all-error-p raw))
        (foreach d (bl2:arr raw)
          (if (and (= (type d) 'STR) (/= (bl2:trim d) "") (/= (strcase (bl2:trim d)) "NONE"))
            (setq out (cons d out)))))))
  (reverse out))

(defun bl2:match-dev (sub devs / u hit)
  (setq u (strcase sub))
  (foreach d devs
    (if (and (null hit) (vl-string-search u (strcase (bl2:str d))))
      (setq hit d)))
  hit)

(defun bl2:is-acad-pdf-pc3 (dev / u)
  (setq u (strcase (bl2:trim dev)))
  (and (/= u "")
       (vl-string-search "PDF" u)
       (wcmatch u "*.PC3")
       (not (vl-string-search "PRIPRINTER" u))
       (not (vl-string-search "PDFFACTORY" u))
       (not (vl-string-search "PDF FACTORY" u))))

(defun bl2:pdf-candidates (preferred devs / out d)
  (setq out nil)
  (if (bl2:is-acad-pdf-pc3 preferred)
    (setq out (cons preferred out)))
  (foreach sub '("DWG TO PDF.PC3"
                 "AUTOCAD PDF (GENERAL DOCUMENTATION).PC3"
                 "AUTOCAD PDF (HIGH QUALITY PRINT).PC3"
                 "AUTOCAD PDF (SMALLEST FILE).PC3"
                 "AUTOCAD PDF (WEB AND MOBILE).PC3")
    (setq d (bl2:match-dev sub devs))
    (if (and d (not (bl2:pos-ci d out)))
      (setq out (cons d out))))
  (foreach dev devs
    (if (and (bl2:is-acad-pdf-pc3 dev) (not (bl2:pos-ci dev out)))
      (setq out (cons dev out))))
  (foreach fb '("DWG To PDF.pc3"
                "AutoCAD PDF (General Documentation).pc3"
                "AutoCAD PDF (High Quality Print).pc3")
    (if (not (bl2:pos-ci fb out))
      (setq out (cons fb out))))
  (reverse out))

(defun bl2:default-device (dev devs)
  (if (and dev (/= (bl2:trim dev) "") (bl2:pos dev devs))
    dev
    (bl2:first
      (list (bl2:match-dev "DWG TO PDF" devs)
            (bl2:match-dev "AUTOCAD PDF (GENERAL" devs)
            (bl2:match-dev "GENERAL DOCUMENTATION" devs)
            (bl2:match-dev "AUTOCAD PDF" devs)
            (bl2:match-dev "PRIPRINTER" devs)
            (bl2:match-dev "PDFFACTORY" devs)
            (bl2:match-dev "PDF FACTORY" devs)
            (car devs)
            "DWG To PDF.pc3"))))

(defun bl2:styles (doc / s nm out)
  (if doc
    (vlax-for s (vla-get-TextStyles doc)
      (setq nm (if (= (type s) 'STR) s (bl2:str (bl2:get s 'Name))))
      (if (/= nm "") (setq out (cons nm out)))))
  (if out (reverse out) '("Standard")))

(defun bl2:ensure-defpoints (doc / lyr)
  (setq lyr (vl-catch-all-apply 'vla-Item (list (vla-get-Layers doc) "Defpoints")))
  (if (or (vl-catch-all-error-p lyr) (null lyr))
    (setq lyr (vl-catch-all-apply 'vla-Add (list (vla-get-Layers doc) "Defpoints"))))
  (if (and lyr (not (vl-catch-all-error-p lyr)))
    (progn
      (bl2:put lyr 'Color 8)
      (bl2:put lyr 'Plottable :vlax-false)
      (bl2:put lyr 'LayerOn :vlax-true)
      (bl2:put lyr 'Freeze :vlax-false)
      (bl2:put lyr 'Lock :vlax-false)))
  "Defpoints")

(defun bl2:fit (bw bh ww hh margin / availw availh s)
  (setq availw (- ww (* 2.0 margin))
        availh (- hh (* 2.0 margin)))
  (if (or (<= availw 0.0) (<= availh 0.0) (<= bw 0.0) (<= bh 0.0))
    nil
    (progn
      (setq s (min (/ availw bw) (/ availh bh)))
      (list s (* bw s) (* bh s) bh))))

(defun bl2:geom (opt itm mmu / dims bb bw bh u land ww hh fit)
  (setq dims (bl2:sheet-dims (bl2:aget opt 'sheet))
        bb (if (and (bl2:tb-active-p) bl2:tb-bounds)
             bl2:tb-bounds
             (if itm (bl2:aget itm 'bounds) nil)))
  (if (or (null dims) (null bb))
    nil
    (progn
      (setq bw (cadr bb) bh (caddr bb)
            u (if (and (numberp mmu) (> mmu 0.0)) mmu 1.0)
            land (cond ((= (bl2:aget opt 'orient) "Landscape") T)
                       ((= (bl2:aget opt 'orient) "Portrait") nil)
                       (T (>= bw bh)))
            ww (if land (car dims) (cadr dims))
            hh (if land (cadr dims) (car dims))
            fit (bl2:fit bw bh ww hh (bl2:aget opt 'margin)))
      (if (null fit)
        nil
        (list ww hh (bl2:aget opt 'margin) (/ (car fit) u) (cadr fit) (caddr fit))))))

(defun bl2:label-box (ww hh margin tw th pos / pad cx cy x1 y1)
  (setq pos (strcase (bl2:str pos)))
  (if (or (= pos "") (= pos "NONE"))
    nil
    (progn
      (setq pad (max 2.0 (* 0.5 margin))
            cx (/ ww 2.0)
            cy (/ hh 2.0))
      (setq x1 (cond
                 ((member pos '("TL" "BL" "LC")) (+ margin pad))
                 ((member pos '("TR" "BR" "RC")) (- ww margin pad tw))
                 (T (- cx (/ tw 2.0)))))
      (setq y1 (cond
                 ((member pos '("TC" "TR" "TL")) (- hh margin pad th))
                 ((member pos '("BC" "BR" "BL")) (+ margin pad))
                 (T (- cy (/ th 2.0)))))
      (list x1 y1 (+ x1 tw) (+ y1 th)))))

(defun bl2:scale-denom (sc)
  (if (and sc (> sc 0.0)) (/ 1.0 sc) 0.0))

(defun bl2:paper-size (lay / r)
  (setq bl2:tmpw nil bl2:tmpp nil)
  (setq r (vl-catch-all-apply 'vla-GetPaperSize (list lay 'bl2:tmpw 'bl2:tmpp)))
  (if (or (vl-catch-all-error-p r)
          (not (numberp bl2:tmpw)) (not (numberp bl2:tmpp))
          (<= bl2:tmpw 0.0) (<= bl2:tmpp 0.0))
    nil
    (list bl2:tmpw bl2:tmpp)))

;;; FIX: vla-GetPaperMargins takes only (LowerLeft, UpperRight) as out-params.
;;; Returns (left bottom right top) in paper units (mm), corrected for rotation.
(defun bl2:paper-margins (lay rot / r ll ur ml mb mr mt)
  (setq bl2:mll nil bl2:mur nil)
  (setq r (vl-catch-all-apply 'vla-GetPaperMargins (list lay 'bl2:mll 'bl2:mur)))
  (if (vl-catch-all-error-p r)
    '(0.0 0.0 0.0 0.0)
    (progn
      (setq ll (bl2:arr bl2:mll)
            ur (bl2:arr bl2:mur))
      (if (and (listp ll) (listp ur)
               (numberp (car ll)) (numberp (cadr ll))
               (numberp (car ur)) (numberp (cadr ur)))
        (progn
          (setq ml (max 0.0 (car ll))
                mb (max 0.0 (cadr ll))
                mr (max 0.0 (car ur))
                mt (max 0.0 (cadr ur)))
          (if (= rot 1)
            (list mb mr mt ml)
            (list ml mb mr mt)))
        '(0.0 0.0 0.0 0.0)))))

(defun bl2:has-sheet-token (s sz / u usz len slen pos prev next hit)
  (setq u (strcase (bl2:str s))
        usz (strcase (bl2:str sz))
        len (strlen usz)
        slen (strlen u)
        pos 0)
  (while (and (null hit) (setq pos (vl-string-search usz u pos)))
    (setq prev (if (> pos 0) (ascii (substr u pos 1)) 32)
          next (if (<= (+ pos len 1) slen) (ascii (substr u (+ pos len 1) 1)) 32))
    (if (and (not (bl2:alpha-p prev)) (not (bl2:alnum-p next)))
      (setq hit T)
      (setq pos (1+ pos))))
  hit)

;;; All canonical media names containing the sheet token, best score first.
(defun bl2:media-cands (lay sz / r loc ucan uloc comb sc names scores)
  (setq r (vl-catch-all-apply 'vla-GetCanonicalMediaNames (list lay)))
  (if (not (vl-catch-all-error-p r))
    (foreach m (bl2:arr r)
      (if (= (type m) 'STR)
        (progn
          (setq loc (vl-catch-all-apply 'vla-GetLocaleMediaName (list lay m))
                ucan (strcase m)
                uloc (if (vl-catch-all-error-p loc) "" (strcase (bl2:str loc)))
                comb (strcat ucan " " uloc))
          (if (or (bl2:has-sheet-token ucan sz) (bl2:has-sheet-token uloc sz))
            (progn
              (setq sc (cond
                         ((or (vl-string-search "FULL_BLEED" comb)
                              (vl-string-search "FULL BLEED" comb)) 4)
                         ((vl-string-search "EXPAND" comb) 3)
                         ((vl-string-search "ISO" comb) 2)
                         (T 1)))
              (setq names (cons m names)
                    scores (cons sc scores))))))))
  (setq names (reverse names) scores (reverse scores))
  ;; vl-sort-i keeps equal scores (vl-sort would drop them)
  (mapcar '(lambda (i) (nth i names)) (vl-sort-i scores '>)))

;;; Paper size matches the nominal sheet (either orientation) within 2 mm
(defun bl2:size-match (got tw th / mx mn)
  (if (and got (numberp (car got)) (numberp (cadr got)))
    (progn
      (setq mx (max (car got) (cadr got))
            mn (min (car got) (cadr got)))
      (and (< (abs (- mx (max tw th))) 2.0)
           (< (abs (- mn (min tw th))) 2.0)))
    nil))

;;; Returns (media-name verified-flag) or nil when no media has the sheet token.
;;; Each candidate is tried and its real paper size is compared to the sheet.
(defun bl2:media-pick (lay sz / dims cands hit)
  (setq dims (bl2:sheet-dims sz)
        cands (bl2:media-cands lay sz))
  (foreach m cands
    (if (null hit)
      (progn
        (bl2:put lay 'CanonicalMediaName m)
        (bl2:put lay 'PaperUnits 1)
        (if (and dims (bl2:size-match (bl2:paper-size lay) (car dims) (cadr dims)))
          (setq hit m)))))
  (cond (hit (list hit T))
        (cands (list (car cands) nil))
        (T nil)))

;;; Name of the standard sheet (A0..A4) whose size equals the paper size, or nil
(defun bl2:nearest-sheet (ps / hit)
  (foreach s bl2:sheets
    (if (and (null hit) (bl2:size-match ps (cadr s) (caddr s)))
      (setq hit (car s))))
  hit)

(defun bl2:sheet-rect (got orient bw bh / maxd mind land)
  (if (or (null got) (not (numberp (car got))) (not (numberp (cadr got))))
    nil
    (progn
      (setq maxd (max (car got) (cadr got))
            mind (min (car got) (cadr got))
            land (cond ((= orient "Landscape") T)
                       ((= orient "Portrait") nil)
                       ((and (numberp bw) (numberp bh) (> bw 0.0) (> bh 0.0)) (>= bw bh))
                       (T T)))
      (if land
        (list maxd mind)
        (list mind maxd)))))

(defun bl2:trans-read (lay / en raw grp pair)
  (setq en (vl-catch-all-apply 'vlax-vla-object->ename (list lay)))
  (if (and en (not (vl-catch-all-error-p en)))
    (progn
      (setq raw (vl-catch-all-apply 'entget (list en '("PLOTTRANSPARENCY"))))
      (if (and raw (not (vl-catch-all-error-p raw)))
        (progn
          (setq grp (assoc -3 raw))
          (if (and grp (listp (cadr grp)))
            (progn
              (setq pair (assoc 1071 (cdr (cadr grp))))
              (if pair (cdr pair)))))))))

(defun bl2:trans-write (lay yes / xt xd)
  (regapp "PLOTTRANSPARENCY")
  (setq xt (vlax-make-safearray vlax-vbInteger '(0 . 1))
        xd (vlax-make-safearray vlax-vbVariant '(0 . 1)))
  (vlax-safearray-fill xt '(1001 1071))
  (vlax-safearray-fill xd (list (vlax-make-variant "PLOTTRANSPARENCY" vlax-vbString)
                                (vlax-make-variant (if yes 1 0) vlax-vbLong)))
  (not (vl-catch-all-error-p (vl-catch-all-apply 'vla-SetXData (list lay xt xd)))))

(defun bl2:ctb-usable-p (ctb / r)
  (setq r (bl2:resolve-ctb-file ctb))
  (and r
       (/= (bl2:trim r) "")
       (/= (bl2:trim r) "-")
       (/= (strcase (bl2:trim r)) "NONE")
       (not (equal (bl2:getvar "PSTYLEMODE") 0))))

(defun bl2:plot-setup (doc lay sz orient printer lw trans bw bh ctb / r mp media raw sheet rot fb)
  (if (= (bl2:trim printer) "")
    (list nil (bl2:t "MSG_BADDEV"))
    (progn
      (setq r (vl-catch-all-apply 'vla-put-ConfigName (list lay printer)))
      (if (vl-catch-all-error-p r)
        (list nil (strcat (bl2:t "MSG_BADDEV") ": " printer))
        (progn
          (vl-catch-all-apply 'vla-RefreshPlotDeviceInfo (list lay))
          (setq mp (bl2:media-pick lay sz))
          (if (null mp)
            (foreach fb '("AutoCAD PDF (General Documentation).pc3" "DWG To PDF.pc3")
              (if (and (null mp)
                       (not (vl-catch-all-error-p (vl-catch-all-apply 'vla-put-ConfigName (list lay fb)))))
                (progn
                  (vl-catch-all-apply 'vla-RefreshPlotDeviceInfo (list lay))
                  (setq mp (bl2:media-pick lay sz))))))
          (if (null mp)
            (list nil (strcat (bl2:t "MSG_BADSHT") ": " sz))
            (progn
              (setq media (car mp))
              (if (not (cadr mp))
                (princ (strcat "\nBL2LA: " (bl2:t "MSG_MEDIAWARN") " (" sz ")")))
              (bl2:put lay 'CanonicalMediaName media)
              (bl2:put lay 'PaperUnits 1)
              (setq raw (bl2:paper-size lay)
                    sheet (bl2:sheet-rect raw orient bw bh))
              (if (null sheet)
                (list nil (strcat (bl2:t "MSG_BADSHT") ": " sz))
                (progn
                  (setq rot (if (/= (>= (car sheet) (cadr sheet))
                                    (>= (car raw) (cadr raw)))
                              1 0))
                  (bl2:put lay 'PlotRotation rot)
                  (bl2:put lay 'PaperUnits 1)
                  (bl2:put lay 'PlotType 5)
                  (bl2:put lay 'UseStandardScale :vlax-true)
                  (bl2:put lay 'StandardScale 16)
                  ;; FIX: plot styles and lineweights are independent options
                  (bl2:put lay 'PlotWithPlotStyles :vlax-true)
                  (bl2:put lay 'PlotWithLineweights (if lw :vlax-true :vlax-false))
                  (if (bl2:ctb-usable-p ctb)
                    (bl2:put lay 'StyleSheet (bl2:resolve-ctb-file ctb)))
                  (bl2:trans-write lay trans)
                  (bl2:put lay 'CenterPlot :vlax-false)
                  (vl-catch-all-apply 'vla-Regen (list doc 1))
                  (list (car sheet) (cadr sheet) rot))))))))))

(defun bl2:drop-auto-vps (lay / o en ed junk)
  (vlax-for o (vla-get-Block lay)
    (if (= (vla-get-ObjectName o) "AcDbViewport")
      (progn
        (setq en (vlax-vla-object->ename o)
              ed (if en (entget en)))
        (if (and ed (assoc 69 ed) (/= (cdr (assoc 69 ed)) 1))
          (setq junk (cons o junk))))))
  (foreach o junk (vl-catch-all-apply 'vla-Delete (list o))))

(defun bl2:add-label (doc text height style margin ww hh pos / sp obj tb tw th box tx ty)
  (if (and (/= (bl2:trim text) "") (> height 0.0)
           pos (/= (strcase (bl2:str pos)) "NONE"))
    (progn
      (setq sp (vla-get-PaperSpace doc)
            tw (max (* height 2.0) (* 0.65 height (strlen text)))
            th height
            box (bl2:label-box ww hh margin tw th pos))
      (if box
        (progn
          (setq obj (vl-catch-all-apply 'vla-AddText
                      (list sp text (vlax-3d-point (list (car box) (cadr box) 0.0)) height)))
          (if (and obj (not (vl-catch-all-error-p obj)))
            (progn
              (if (and (/= (bl2:trim style) "")
                       (not (vl-catch-all-error-p
                              (vl-catch-all-apply 'vla-Item (list (vla-get-TextStyles doc) style)))))
                (bl2:put obj 'StyleName style))
              (bl2:put obj 'Layer "0")
              (setq tb (bl2:bounds obj))
              (if tb
                (progn
                  (setq box (bl2:label-box ww hh margin (cadr tb) (caddr tb) pos)
                        tx (/ (+ (car box) (caddr box)) 2.0)
                        ty (/ (+ (cadr box) (cadddr box)) 2.0))
                  (vl-catch-all-apply 'vla-Move
                    (list obj
                          (vlax-3d-point (list (caar tb) (cadar tb) 0.0))
                          (vlax-3d-point (list tx ty 0.0))))))
              obj)))))))

(defun bl2:zoom-sheet (acad doc ww hh margin / pad)
  (bl2:put doc 'MSpace :vlax-false)
  (setq pad (max 5.0 margin))
  (if (vl-catch-all-error-p
        (vl-catch-all-apply 'vla-ZoomWindow
          (list acad
                (vlax-3d-point (list (- pad) (- pad) 0.0))
                (vlax-3d-point (list (+ ww pad) (+ hh pad) 0.0)))))
    (vl-catch-all-apply 'vla-ZoomExtents (list acad))))

;;; Page-setup reuse key: layouts that share it are configured once, then CopyFrom
(defun bl2:ps-key (opt bw bh / land)
  (setq land (cond ((= (bl2:aget opt 'orient) "Landscape") T)
                   ((= (bl2:aget opt 'orient) "Portrait") nil)
                   (T (>= bw bh))))
  (strcat (bl2:str (bl2:aget opt 'sheet)) "|" (if land "L" "P") "|"
          (bl2:str (bl2:aget opt 'device)) "|"
          (if (bl2:aget opt 'lw) "1" "0") (if (bl2:aget opt 'trans) "1" "0") "|"
          (bl2:str (bl2:aget opt 'ctb))))

;;; Clone the Master Title Block (`tbobj`) into `space` (PaperSpace or ModelSpace),
;;; scaled & moved so its bounding box lower-left lands at `(tx1, ty1)` with size `(tw, th)`.
(defun bl2:place-tb-copy (doc tbobj space tx1 ty1 tw th / sa res cp b0 bw0 bh0 pmin0 ip0 ix0 iy0 sc nx ny bname sx sy sz rot pair)
  (setq b0 (if bl2:tb-bounds bl2:tb-bounds (bl2:bounds tbobj)))
  (if (null b0)
    nil
    (progn
      (setq bw0 (cadr b0)
            bh0 (caddr b0)
            pmin0 (nth 3 b0)
            ip0 (bl2:arr (bl2:get tbobj 'InsertionPoint))
            ix0 (if ip0 (car ip0) (car pmin0))
            iy0 (if ip0 (cadr ip0) (cadr pmin0))
            sc (/ tw (max 1e-6 bw0))
            nx (+ tx1 (* (- ix0 (car pmin0)) sc))
            ny (+ ty1 (* (- iy0 (cadr pmin0)) sc))
            sa (vlax-make-safearray vlax-vbObject '(0 . 0)))
      (vlax-safearray-put-element sa 0 tbobj)
      (setq res (vl-catch-all-apply 'vla-CopyObjects (list doc sa space)))
      (if (and (not (vl-catch-all-error-p res)) (setq res (bl2:arr res)) (car res))
        (progn
          (setq cp (car res))
          (vl-catch-all-apply 'vla-Move
            (list cp
                  (vlax-3d-point (list ix0 iy0 0.0))
                  (vlax-3d-point (list nx ny 0.0))))
          (if (> (abs (- sc 1.0)) 1e-6)
            (vl-catch-all-apply 'vla-ScaleEntity
              (list cp (vlax-3d-point (list nx ny 0.0)) sc))))
        (progn
          (setq bname (bl2:effname tbobj)
                sx (* sc (bl2:first (list (bl2:get tbobj 'XScaleFactor) 1.0)))
                sy (* sc (bl2:first (list (bl2:get tbobj 'YScaleFactor) 1.0)))
                sz (* sc (bl2:first (list (bl2:get tbobj 'ZScaleFactor) 1.0)))
                rot (bl2:first (list (bl2:get tbobj 'Rotation) 0.0))
                cp (vl-catch-all-apply 'vla-InsertBlock
                     (list space (vlax-3d-point (list nx ny 0.0)) bname sx sy sz rot)))
          (if (and cp (not (vl-catch-all-error-p cp)))
            (foreach pair (bl2:attrs tbobj)
              (bl2:set-block-attr cp (car pair) (cdr pair))))))
      (if (or (null cp) (vl-catch-all-error-p cp))
        nil
        (progn
          (vl-catch-all-apply 'vla-Update (list cp))
          cp)))))

;;; Apply Title & Numbering attribute updates on a placed Title Block copy `cp`
(defun bl2:apply-tb-attrs (cp opt itm seq tot / tattr nattr ptitle origt orign newt newn)
  (setq tattr (bl2:trim (bl2:aget opt 'tb_tattr))
        nattr (bl2:trim (bl2:aget opt 'tb_nattr))
        ptitle (bl2:first (list (bl2:aget itm 'plan_title) (bl2:aget itm 'name))))
  (if (and (/= tattr "") (/= tattr "-"))
    (progn
      (setq origt (bl2:str (cdr (bl2:assoc-ci tattr bl2:tb-attrs)))
            newt (bl2:eval-tb-title-attr opt origt ptitle seq tot))
      (bl2:set-block-attr cp tattr newt)))
  (if (and (/= nattr "") (/= nattr "-"))
    (progn
      (setq orign (bl2:str (cdr (bl2:assoc-ci nattr bl2:tb-attrs)))
            newn (bl2:eval-tb-num-attr opt orign seq tot))
      (bl2:set-block-attr cp nattr newn))))

;;; Copy entities inside plan box `pbb` to a target box `(tx1 ty1 tw th)` in Model Space
(defun bl2:copy-plan-to-box (acad doc pbb tx1 ty1 tw th / pmin pmax cx cy bw bh ss i en obj b
                             objs sa res copies pfit sc o c)
  (setq cx (caar pbb) cy (cadar pbb) bw (cadr pbb) bh (caddr pbb)
        pmin (nth 3 pbb) pmax (nth 4 pbb))
  (vl-catch-all-apply 'vla-ZoomWindow
    (list acad
          (vlax-3d-point (list (car pmin) (cadr pmin) 0.0))
          (vlax-3d-point (list (car pmax) (cadr pmax) 0.0))))
  (setq ss (ssget "_C" (trans (list (car pmin) (cadr pmin) 0.0) 0 1)
                       (trans (list (car pmax) (cadr pmax) 0.0) 0 1)
                       '((410 . "Model"))))
  (if ss
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq en (ssname ss i)
              i (1+ i)
              obj (vl-catch-all-apply 'vlax-ename->vla-object (list en)))
        (if (and obj (not (vl-catch-all-error-p obj)) (setq b (bl2:bounds obj)))
          (if (and (<= (cadr b) (* 1.05 bw)) (<= (caddr b) (* 1.05 bh))
                   (>= (caar b) (car pmin)) (<= (caar b) (car pmax))
                   (>= (cadar b) (cadr pmin)) (<= (cadar b) (cadr pmax)))
            (setq objs (cons obj objs)))))
      (if objs
        (progn
          (setq sa (vlax-make-safearray vlax-vbObject (cons 0 (1- (length objs))))
                i 0)
          (foreach o objs
            (vlax-safearray-put-element sa i o)
            (setq i (1+ i)))
          (setq res (vl-catch-all-apply 'vla-CopyObjects (list doc sa (vla-get-ModelSpace doc)))
                pfit (bl2:fit bw bh tw th 0.0)
                sc (if pfit (car pfit) 1.0))
          (if (and (not (vl-catch-all-error-p res)) (setq copies (bl2:arr res)))
            (foreach c copies
              (vl-catch-all-apply 'vla-Move
                (list c
                      (vlax-3d-point (list cx cy 0.0))
                      (vlax-3d-point (list (+ tx1 (/ tw 2.0)) (+ ty1 (/ th 2.0)) 0.0))))
              (if (> (abs (- sc 1.0)) 1e-5)
                (vl-catch-all-apply 'vla-ScaleEntity
                  (list c (vlax-3d-point (list (+ tx1 (/ tw 2.0)) (+ ty1 (/ th 2.0)) 0.0)) sc))))))))))

(defun bl2:create-one (acad doc layouts itm opt / bb cx cy bw bh name seq lay
                       dims ww hh rot pm ml mb mr mt effm vpx vpy
                       fit sc fitw fith want vplay vp r sc2 lpat lseed
                       key ent twist tbmode tbplace tot tbb tbw tbh rx1 ry1 rx2 ry2
                       tx1 ty1 cp eax1 eay1 eax2 eay2 eaw eah pfit mssc msw msh msx1 msy1)
  (setq bb (bl2:aget itm 'bounds)
        cx (caar bb) cy (cadar bb) bw (cadr bb) bh (caddr bb)
        name (bl2:str (bl2:aget itm 'name))
        seq (bl2:first (list (bl2:aget itm 'seq) 1))
        tot (max 1 (if bl2:items (length bl2:items) 1))
        twist (bl2:first (list (bl2:aget itm 'twist) 0.0))
        tbmode (and (bl2:tb-active-p) (bl2:aget itm 'plan_title))
        tbplace (bl2:first (list (bl2:aget opt 'tb_place) 0)))
  ;; If Titleblock Composer mode is active with Model Space placement (1 or 2),
  ;; assemble the Titleblock in Model Space first so the viewport frames it:
  (if (and tbmode (> tbplace 0))
    (progn
      (setvar "TILEMODE" 1)
      (setq tbb bl2:tb-bounds
            tbw (cadr tbb) tbh (caddr tbb)
            rx1 (nth 0 bl2:tb-rel) ry1 (nth 1 bl2:tb-rel)
            rx2 (nth 2 bl2:tb-rel) ry2 (nth 3 bl2:tb-rel))
      (if (= tbplace 1)
        ;; Mode 1: Fit a copy of the Titleblock around the existing plan in Model Space (0 offset)
        (progn
          (setq eaw (max 1e-4 (* (- rx2 rx1) tbw))
                eah (max 1e-4 (* (- ry2 ry1) tbh))
                mssc (max (/ bw eaw) (/ bh eah))
                msw (* tbw mssc)
                msh (* tbh mssc)
                msx1 (- cx (* (/ (+ rx1 rx2) 2.0) msw))
                msy1 (- cy (* (/ (+ ry1 ry2) 2.0) msh))
                cp (bl2:place-tb-copy doc bl2:tb-obj (vla-get-ModelSpace doc) msx1 msy1 msw msh))
          (if cp (bl2:apply-tb-attrs cp opt itm seq tot))
          (setq cx (+ msx1 (/ msw 2.0))
                cy (+ msy1 (/ msh 2.0))
                bw msw
                bh msh))
        ;; Mode 2: Place 1:1 Titleblock + scaled copy of plan in a new row in Model Space
        (progn
          (setq msx1 (+ (car (nth 3 tbb)) (* (1- seq) 1.15 tbw))
                msy1 (+ (cadr (nth 4 tbb)) (* 0.35 tbh))
                cp (bl2:place-tb-copy doc bl2:tb-obj (vla-get-ModelSpace doc) msx1 msy1 tbw tbh))
          (if cp (bl2:apply-tb-attrs cp opt itm seq tot))
          (bl2:copy-plan-to-box acad doc bb
            (+ msx1 (* rx1 tbw)) (+ msy1 (* ry1 tbh))
            (* (- rx2 rx1) tbw) (* (- ry2 ry1) tbh))
          (setq cx (+ msx1 (/ tbw 2.0))
                cy (+ msy1 (/ tbh 2.0))
                bw tbw
                bh tbh)))))
  (setq lay (vla-Add layouts name))
  (setvar "TILEMODE" 0)
  (setvar "CTAB" name)
  (bl2:put doc 'ActiveSpace 0)
  (setq key (bl2:ps-key opt bw bh)
        ent (cdr (assoc key bl2:pscache))
        dims nil)
  (if ent
    (progn
      (setq r (vl-catch-all-apply 'vla-CopyFrom (list lay (car ent))))
      (if (vl-catch-all-error-p r)
        (setq ent nil)
        (progn
          (bl2:trans-write lay (bl2:aget opt 'trans))
          (vl-catch-all-apply 'vla-Regen (list doc 1))
          (setq dims (cadr ent))))))
  (if (null dims)
    (setq dims (bl2:plot-setup doc lay (bl2:aget opt 'sheet) (bl2:aget opt 'orient)
                               (bl2:aget opt 'device) (bl2:aget opt 'lw)
                               (bl2:aget opt 'trans)
                               (if (and tbmode (= tbplace 0)) (cadr bl2:tb-bounds) bw)
                               (if (and tbmode (= tbplace 0)) (caddr bl2:tb-bounds) bh)
                               (bl2:aget opt 'ctb))))
  (if (not (numberp (car dims)))
    (list nil (cadr dims))
    (progn
      (setq ww (car dims)
            hh (cadr dims)
            rot (caddr dims)
            pm (bl2:paper-margins lay rot)
            ml (nth 0 pm) mb (nth 1 pm) mr (nth 2 pm) mt (nth 3 pm)
            effm (bl2:aget opt 'margin)
            vpx (/ (- ww ml mr) 2.0)
            vpy (/ (- hh mb mt) 2.0)
            fit (if (and tbmode (= tbplace 0))
                  (bl2:fit (cadr bl2:tb-bounds) (caddr bl2:tb-bounds) (- ww ml mr) (- hh mb mt) effm)
                  (bl2:fit bw bh (- ww ml mr) (- hh mb mt) effm)))
      (if (null fit)
        (list nil (bl2:t "MSG_MRGBIG"))
        (progn
          (if (and tbmode (= tbplace 0))
            (progn
              (setq fitw (cadr fit)
                    fith (caddr fit)
                    tx1 (- vpx (/ fitw 2.0))
                    ty1 (- vpy (/ fith 2.0))
                    cp (bl2:place-tb-copy doc bl2:tb-obj (vla-get-PaperSpace doc) tx1 ty1 fitw fith))
              (if cp (bl2:apply-tb-attrs cp opt itm seq tot))
              (setq rx1 (nth 0 bl2:tb-rel) ry1 (nth 1 bl2:tb-rel)
                    rx2 (nth 2 bl2:tb-rel) ry2 (nth 3 bl2:tb-rel)
                    eax1 (+ tx1 (* rx1 fitw))
                    eay1 (+ ty1 (* ry1 fith))
                    eax2 (+ tx1 (* rx2 fitw))
                    eay2 (+ ty1 (* ry2 fith))
                    eaw (max 1.0 (- eax2 eax1))
                    eah (max 1.0 (- eay2 eay1))
                    vpx (/ (+ eax1 eax2) 2.0)
                    vpy (/ (+ eay1 eay2) 2.0)
                    ;; Zero offset (0.0): Viewport matches the exact picked Empty Area (eaw x eah)
                    pfit (bl2:fit bw bh eaw eah 0.0)
                    sc (car pfit)
                    fitw eaw
                    fith eah
                    want (/ eah sc)
                    vplay (bl2:ensure-defpoints doc)))
            (setq sc (car fit)
                  fitw (cadr fit)
                  fith (caddr fit)
                  want (nth 3 fit)
                  vplay (bl2:ensure-defpoints doc)))
          (bl2:drop-auto-vps lay)
          (setq vp (vl-catch-all-apply 'vla-AddPViewport
                     (list (vla-get-PaperSpace doc)
                           (vlax-3d-point (list vpx vpy 0.0))
                           fitw fith)))
          (if (or (vl-catch-all-error-p vp) (null vp))
            (list nil (strcat "AddPViewport: " (bl2:errmsg vp)))
            (progn
              (bl2:put vp 'Layer vplay)
              (bl2:put vp 'Color 8)
              (vla-Display vp :vlax-true)
              (vla-Update vp)
              (bl2:zoom-sheet acad doc ww hh effm)
              (bl2:put doc 'MSpace :vlax-true)
              (bl2:put doc 'ActivePViewport vp)
              (bl2:put vp 'Direction (vlax-3d-point '(0.0 0.0 1.0)))
              (bl2:put vp 'TwistAngle (* bl2:twist-sign twist))
              (setq r (vl-catch-all-apply 'vla-ZoomCenter
                         (list acad (vlax-3d-point (list cx cy 0.0)) want)))
              (bl2:put vp 'CustomScale sc)
              (vl-catch-all-apply 'vla-ZoomCenter
                (list acad (vlax-3d-point (list cx cy 0.0)) want))
              (bl2:put doc 'MSpace :vlax-false)
              (if (vl-catch-all-error-p r)
                (list nil (strcat "ZoomCenter: " (bl2:errmsg r)))
                (progn
                  (bl2:put vp 'DisplayLocked :vlax-true)
                  (bl2:put vp 'UCSIconOn :vlax-false)
                  (vla-Update vp)
                  (setq sc2 (bl2:get vp 'CustomScale))
                  (if (or (null sc2) (<= sc2 0.0) (> (abs (- sc2 sc)) (* 0.02 sc)))
                    (list nil "Viewport scale verification failed.")
                    (progn
                      (if (and (bl2:aget opt 'label)
                               (/= (strcase (bl2:str (bl2:aget opt 'labpos))) "NONE"))
                        (progn
                          (setq lpat (bl2:aget opt 'labelptn)
                                lseed (bl2:seed (bl2:parse lpat) (bl2:aget opt 'startnum) (bl2:aget opt 'digits)))
                          (bl2:add-label doc
                            (bl2:pat-eval lpat itm seq (cadr lseed))
                            (bl2:aget opt 'labelht) (bl2:aget opt 'style)
                            effm (- ww ml mr) (- hh mb mt) (bl2:aget opt 'labpos))))
                      (bl2:zoom-sheet acad doc ww hh effm)
                      ;; remember this layout as a page-setup template
                      (if (null (assoc key bl2:pscache))
                        (setq bl2:pscache (cons (list key lay dims) bl2:pscache)))
                      (list T lay))))))))))))

(defun bl2:cleanup-layout (doc layouts name / safe obj)
  (vl-catch-all-apply 'vla-put-MSpace (list doc :vlax-false))
  (vlax-for obj layouts
    (if (and (null safe)
             (/= (strcase (vla-get-Name obj)) "MODEL")
             (/= (strcase (vla-get-Name obj)) (strcase name)))
      (setq safe (vla-get-Name obj))))
  (if safe
    (progn
      (vl-catch-all-apply 'setvar (list "CTAB" safe))
      (setq obj (vl-catch-all-apply 'vla-Item (list layouts name)))
      (if (not (vl-catch-all-error-p obj))
        (vl-catch-all-apply 'vla-Delete (list obj))))))

(defun bl2:create-all (acad doc items opt / layouts ok fail errs cnt tot res nm lastok lastitm g itm)
  (setq layouts (vla-get-Layouts doc)
        bl2:s-lcv (bl2:getvar "LAYOUTCREATEVIEWPORT")
        bl2:s-spf (bl2:getvar "SHOWPAGESETUPFORNEWLAYOUTS")
        bl2:s-doc doc
        bl2:pscache nil
        ok 0 fail 0 cnt 0 tot (length items))
  (if bl2:s-lcv (bl2:setvar "LAYOUTCREATEVIEWPORT" 0))
  (if bl2:s-spf (bl2:setvar "SHOWPAGESETUPFORNEWLAYOUTS" 0))
  (vla-StartUndoMark doc)
  (setq bl2:s-undo T)
  (foreach itm items
    (setq cnt (1+ cnt)
          nm (bl2:str (bl2:aget itm 'name))
          res (vl-catch-all-apply 'bl2:create-one (list acad doc layouts itm opt)))
    (cond
      ((vl-catch-all-error-p res)
       (setq fail (1+ fail) errs (cons (strcat nm ": " (bl2:errmsg res)) errs))
       (bl2:cleanup-layout doc layouts nm))
      ((null (car res))
       (setq fail (1+ fail) errs (cons (strcat nm ": " (cadr res)) errs))
       (bl2:cleanup-layout doc layouts nm))
      (T (setq ok (1+ ok) lastok nm lastitm itm)))
    (princ (strcat "\r" (bl2:t "MSG_PROG") " " (itoa cnt) "/" (itoa tot))))
  (if (and lastok lastitm)
    (progn
      (setvar "TILEMODE" 0)
      (setvar "CTAB" lastok)
      (setq g (bl2:geom opt lastitm bl2:mmu))
      (if g (bl2:zoom-sheet acad doc (nth 0 g) (nth 1 g) (nth 2 g)))))
  (vla-EndUndoMark doc)
  (setq bl2:s-undo nil)
  (if bl2:s-lcv (bl2:setvar "LAYOUTCREATEVIEWPORT" bl2:s-lcv))
  (if bl2:s-spf (bl2:setvar "SHOWPAGESETUPFORNEWLAYOUTS" bl2:s-spf))
  (setq bl2:s-lcv nil bl2:s-spf nil bl2:pscache nil)
  (if errs
    (bl2:write-log "Create layouts"
      (cons (strcat "Created: " (itoa ok) "  Failed: " (itoa fail))
            (reverse errs))))
  (list ok fail (reverse errs)))

;;; ============================================================================
;;; 7. Layout & Plot Manager Operations (Page 2 - Multi-Select Enabled)
;;; ============================================================================

(defun bl2:ordered-layouts (doc / o lst)
  (if doc
    (vlax-for o (vla-get-Layouts doc)
      (if (/= (strcase (vla-get-Name o)) "MODEL")
        (setq lst (cons o lst)))))
  (vl-sort lst
    (function
      (lambda (a b / ta tb)
        (setq ta (bl2:first (list (bl2:get a 'TabOrder) 999))
              tb (bl2:first (list (bl2:get b 'TabOrder) 999)))
        (if (/= ta tb)
          (< ta tb)
          (< (vla-get-Name a) (vla-get-Name b)))))))

(defun bl2:apply-taborder (lays / i)
  (setq i 0)
  (foreach l lays
    (setq i (1+ i))
    (bl2:put l 'TabOrder i)))

(defun bl2:mgr-format-rows (lays / i ps dev out)
  (setq i 0)
  (foreach l lays
    (setq i (1+ i)
          ps (bl2:paper-size l)
          dev (bl2:str (bl2:get l 'ConfigName)))
    (if (= dev "") (setq dev "-"))
    (setq out (cons (strcat (bl2:pad i 3) "  " (vla-get-Name l)
                            (if ps (strcat "  [" (rtos (car ps) 2 0) "x" (rtos (cadr ps) 2 0) "]") "")
                            "  |  " dev)
                    out)))
  (reverse out))

;;; Multi-select Move Up (dir = -1) or Move Down (dir = 1).
;;; Returns the updated sorted list of selected 0-based indices.
(defun bl2:mgr-move (doc idxs dir / lays n sel i newset moved)
  (setq lays (bl2:ordered-layouts doc)
        n (length lays)
        sel (bl2:parse-sel idxs n)
        newset nil)
  (if (> n 1)
    (if (< dir 0)
      (progn
        (setq i 0)
        (while (< i n)
          (if (member i sel)
            (if (and (> i 0) (not (member (1- i) newset)))
              (setq lays (bl2:list-swap lays (1- i) i)
                    newset (cons (1- i) newset)
                    moved T)
              (setq newset (cons i newset))))
          (setq i (1+ i))))
      (progn
        (setq i (1- n))
        (while (>= i 0)
          (if (member i sel)
            (if (and (< i (1- n)) (not (member (1+ i) newset)))
              (setq lays (bl2:list-swap lays i (1+ i))
                    newset (cons (1+ i) newset)
                    moved T)
              (setq newset (cons i newset))))
          (setq i (1- i))))))
  (if moved (bl2:apply-taborder lays))
  (if newset (vl-sort newset '<) sel))

;;; Natural sort: E-2 comes before E-10
(defun bl2:mgr-sort (doc rev / lays)
  (setq lays (bl2:ordered-layouts doc))
  (if (> (length lays) 1)
    (progn
      (setq lays (if rev
                   (reverse lays)
                   (vl-sort lays '(lambda (a b) (bl2:nat-less (vla-get-Name a) (vla-get-Name b))))))
      (bl2:apply-taborder lays)))
  '(0))

(defun bl2:mgr-rename-one (doc idxs newname / lays n sel lay clean existing i num nm)
  (setq lays (bl2:ordered-layouts doc)
        n (length lays)
        sel (bl2:parse-sel idxs n)
        clean (bl2:clean-name newname)
        existing (mapcar '(lambda (x) (strcase (vla-get-Name x))) lays))
  (if (/= clean "")
    (if (= (length sel) 1)
      (progn
        (setq lay (nth (car sel) lays))
        (if (and lay (not (member (strcase clean) existing)))
          (progn
            (bl2:put lay 'Name clean))))
      (progn
        (setq num 1)
        (foreach i sel
          (setq lay (nth i lays)
                nm (bl2:clean-name (strcat clean "-" (itoa num))))
          (while (member (strcase nm) existing)
            (setq num (1+ num)
                  nm (bl2:clean-name (strcat clean "-" (itoa num)))))
          (if (and lay (bl2:put lay 'Name nm))
            (progn
              (setq existing (cons (strcase nm) existing))))
          (setq num (1+ num)))))))

;;; FIX: original names are captured BEFORE the temporary renaming, so {name}
;;; works; duplicate results are made unique; failures restore the old name.
(defun bl2:mgr-rename-all (doc pat / lays olds steps seed start digits i num nm used)
  (setq lays (bl2:ordered-layouts doc)
        pat (bl2:trim pat))
  (if (and lays (/= pat ""))
    (progn
      (setq olds (mapcar 'vla-get-Name lays)
            steps (bl2:parse pat)
            seed (bl2:seed steps 1 3)
            start (car seed)
            digits (cadr seed)
            i 0)
      (foreach l lays
        (setq i (1+ i))
        (bl2:put l 'Name (strcat "__BL2TMP_" (itoa i))))
      (setq num start i 0 used nil)
      (foreach l lays
        (setq nm (bl2:clean-name
                   (bl2:pat-eval pat
                     (list (cons 'block "") (cons 'name (nth i olds)) (cons 'attrs nil))
                     num digits)))
        (if (= nm "") (setq nm (strcat "Layout-" (itoa num))))
        (while (member (strcase nm) used)
          (setq nm (strcat nm "-" (itoa num))))
        (setq used (cons (strcase nm) used))
        (if (not (bl2:put l 'Name nm))
          (bl2:put l 'Name (nth i olds)))
        (setq num (1+ num)
              i (1+ i))))))

(defun bl2:mgr-delete (doc idxs all / layouts lays n sel i safe tmpnm remcnt)
  (setq layouts (vla-get-Layouts doc)
        lays (bl2:ordered-layouts doc)
        n (length lays)
        sel (bl2:parse-sel idxs n))
  (if lays
    (if (or all (>= (length sel) n))
      (progn
        (setq tmpnm "Layout1")
        (if (member (strcase tmpnm) (mapcar '(lambda (x) (strcase (vla-get-Name x))) lays))
          (setq tmpnm "Layout-New"))
        (setq safe (vl-catch-all-apply 'vla-Add (list layouts tmpnm)))
        (if (and safe (not (vl-catch-all-error-p safe)))
          (progn
            (setvar "TILEMODE" 0)
            (setvar "CTAB" (vla-get-Name safe))
            (foreach l lays
              (vl-catch-all-apply 'vla-Delete (list l)))
            (bl2:put safe 'Name "Layout1")))
        (setq sel '(0)))
      (progn
        (setq i 0 safe nil)
        (foreach l lays
          (if (and (null safe) (not (member i sel)))
            (setq safe l))
          (setq i (1+ i)))
        (if safe
          (progn
            (setvar "TILEMODE" 0)
            (setvar "CTAB" (vla-get-Name safe))
            (foreach idx sel
              (if (and (>= idx 0) (< idx n))
                (vl-catch-all-apply 'vla-Delete (list (nth idx lays)))))))
        (setq remcnt (max 1 (- n (length sel)))
              sel (list (max 0 (min (car sel) (1- remcnt))))))))
  sel)

;;; Changes the plotter AND re-selects the matching media for each target layout
;;; (supports multi-selected layouts via idxs).
(defun bl2:mgr-update-plotter (doc idxs dev all / lays n sel targets cnt ps sz mp)
  (setq lays (bl2:ordered-layouts doc)
        n (length lays)
        sel (bl2:parse-sel idxs n)
        targets (if all lays (mapcar '(lambda (i) (nth i lays)) sel))
        cnt 0)
  (if (/= (bl2:trim dev) "")
    (foreach l targets
      (if l
        (progn
          (setq ps (bl2:paper-size l)
                sz (bl2:nearest-sheet ps))
          (if (not (vl-catch-all-error-p (vl-catch-all-apply 'vla-put-ConfigName (list l dev))))
            (progn
              (vl-catch-all-apply 'vla-RefreshPlotDeviceInfo (list l))
              (if sz
                (progn
                  (setq mp (bl2:media-pick l sz))
                  (if mp
                    (progn
                      (bl2:put l 'CanonicalMediaName (car mp))
                      (bl2:put l 'PaperUnits 1)))))
              (setq cnt (1+ cnt))))))))
  (princ (strcat "\n" (bl2:t "MSG_DEVUPD") ": " (itoa cnt) " -> " dev))
  cnt)

;;; Verify that a plotted PDF file exists and is non-empty (> 64 bytes)
(defun bl2:valid-pdf-p (path / f sz)
  (and path
       (/= (bl2:trim path) "")
       (setq f (findfile path))
       (setq sz (vl-catch-all-apply 'vl-file-size (list f)))
       (numberp sz)
       (> sz 64)))

(defun bl2:delete-file-quiet (path / f)
  (if (and path (/= (bl2:trim path) "") (setq f (findfile path)))
    (vl-catch-all-apply 'vl-file-delete (list f))))

;;; If `dir\base.pdf` already exists or is locked/open in a PDF viewer,
;;; automatically generate `dir\base_01.pdf`, `dir\base_02.pdf`, etc.
(defun bl2:safe-pdf-path (dir base / p i cand)
  (setq p (strcat dir "\\" base ".pdf"))
  (if (null (findfile p))
    p
    (progn
      (setq i 1
            cand (strcat dir "\\" base "_" (bl2:pad i 2) ".pdf"))
      (while (findfile cand)
        (setq i (1+ i)
              cand (strcat dir "\\" base "_" (bl2:pad i 2) ".pdf")))
      (princ (strcat "\nBL2LA: " (bl2:t "MSG_PDFREN") " -> " cand))
      cand)))

(defun bl2:plot-layouts (doc idxs / plotobj lays n targets cnt r errs cfg dir base pdfpath lay)
  (setq plotobj (bl2:get doc 'Plot)
        lays (bl2:ordered-layouts doc)
        n (length lays)
        targets (if idxs
                  (mapcar '(lambda (i) (nth i lays)) (bl2:parse-sel idxs n))
                  lays)
        dir (bl2:dwg-dir)
        base (bl2:dwg-base)
        cnt 0
        bl2:s-bgp (bl2:getvar "BACKGROUNDPLOT"))
  (if (numberp bl2:s-bgp) (bl2:setvar "BACKGROUNDPLOT" 0))
  (if (or (bl2:nopale-p (bl2:aget bl2:opt 'ctb)) (bl2:nopale-p (bl2:aget bl2:opt 'mp_ctb)))
    (bl2:apply-nopale doc))
  (setvar "TILEMODE" 0)
  (foreach lay targets
    (if lay
      (progn
        (setvar "CTAB" (vla-get-Name lay))
        (vl-catch-all-apply 'vla-RefreshPlotDeviceInfo (list lay))
        (setq cfg (bl2:str (bl2:get lay 'ConfigName)))
        (if plotobj
          (if (bl2:is-acad-pdf-pc3 cfg)
            (progn
              (setq pdfpath (bl2:safe-pdf-path dir (strcat base "_" (bl2:clean-name (vla-get-Name lay)))))
              (bl2:delete-file-quiet pdfpath)
              (setq r (vl-catch-all-apply 'vla-PlotToFile (list plotobj pdfpath cfg)))
              (if (or (vl-catch-all-error-p r) (eq r :vlax-false) (not (bl2:valid-pdf-p pdfpath)))
                (progn
                  (bl2:delete-file-quiet pdfpath)
                  (setq r (vl-catch-all-apply 'vla-PlotToFile (list plotobj pdfpath)))))
              (if (bl2:valid-pdf-p pdfpath)
                (setq cnt (1+ cnt))
                (setq errs (cons (strcat (vla-get-Name lay) ": " (bl2:errmsg r)) errs))))
            (progn
              (setq r (vl-catch-all-apply 'vla-PlotToDevice (list plotobj cfg)))
              (if (or (vl-catch-all-error-p r) (eq r :vlax-false))
                (setq r (vl-catch-all-apply 'vla-PlotToDevice (list plotobj))))
              (if (or (vl-catch-all-error-p r) (eq r :vlax-false))
                (setq errs (cons (strcat (vla-get-Name lay) ": " (bl2:errmsg r)) errs))
                (setq cnt (1+ cnt)))))
          (setq cnt (1+ cnt))))))
  (bl2:restore-nopale)
  (if (numberp bl2:s-bgp) (bl2:setvar "BACKGROUNDPLOT" bl2:s-bgp))
  (setq bl2:s-bgp nil)
  (princ (strcat "\n" (bl2:t "MSG_PLOTCNT") ": " (itoa cnt)))
  (if errs
    (bl2:write-log "Plot layouts"
      (cons (strcat (bl2:t "MSG_PLOTCNT") ": " (itoa cnt) "/" (itoa (length targets)))
            (reverse errs))))
  cnt)

(defun bl2:open-publish (doc / r)
  (vl-catch-all-apply 'initdia (list 1))
  (setq r (vl-catch-all-apply 'vl-cmdf (list "_.PUBLISH")))
  (if (vl-catch-all-error-p r)
    (vl-catch-all-apply 'vla-SendCommand (list doc "_.PUBLISH\n")))
  T)

;;; Shared DSD + -PUBLISH helper: publishes `lays` (list of VLA Layout objects)
;;; from saved drawing `doc` into a single multi-page PDF at `pdfpath`.
(defun bl2:publish-dsd-layouts (doc lays pdfpath outdir / base dwg dsd f r lines oldfd)
  (if (or (null lays)
          (equal (bl2:getvar "DWGTITLED") 0)
          (= (bl2:str (bl2:getvar "DWGPREFIX")) ""))
    nil
    (progn
      (if (or (null outdir) (= (bl2:trim outdir) ""))
        (setq outdir (bl2:dwg-dir)))
      (if (or (null pdfpath) (= (bl2:trim pdfpath) ""))
        (setq pdfpath (strcat outdir "\\" (bl2:dwg-base) ".pdf")))
      (bl2:delete-file-quiet pdfpath)
      (vl-catch-all-apply 'vla-Save (list doc))
      (setq base (bl2:dwg-base)
            dwg (strcat (bl2:str (bl2:getvar "DWGPREFIX")) (bl2:str (bl2:getvar "DWGNAME")))
            dsd (strcat outdir "\\" base "_BL2LA.dsd")
            lines (list "[DWF6Version]" "Ver=1" "[DWF6MinorVersion]" "MinorVer=1"))
      (foreach l lays
        (setq lines
          (append lines
            (list (strcat "[DWF6Sheet:" base "-" (vla-get-Name l) "]")
                  (strcat "DWG=" dwg)
                  (strcat "Layout=" (vla-get-Name l))
                  "Setup="
                  (strcat "OriginalSheetPath=" dwg)
                  "Has Plot Port=0"
                  "Has3DDWF=0"))))
      (setq lines
        (append lines
          (list "[Target]" "Type=6"
                (strcat "DWF=" pdfpath)
                (strcat "OUT=" outdir "\\")
                "PWD="
                "[PdfOptions]"
                "IncludeHyperlinks=TRUE"
                "CreateBookmarks=TRUE"
                "CaptureFontsInDrawing=TRUE"
                "ConvertTextToGeometry=FALSE"
                "VectorResolution=1200"
                "RasterResolution=400"
                "[AutoCAD Block Data]"
                "IncludeBlockInfo=0"
                "BlockTmplFilePath="
                "BlockTmplFileName="
                "JobID=0"
                "[SheetSet Properties]"
                "IsSheetSet=FALSE"
                "IsHomogeneous=FALSE"
                "SheetSet Name="
                "NoOfCopies=1"
                "PlotStampOn=FALSE"
                "PlotStampParameters="
                "IncludeLayerInfo=FALSE"
                "Precision=0"
                "OverwriteIfFileExists=TRUE")))
      (setq f (vl-catch-all-apply 'open (list dsd "w")))
      (if (or (null f) (vl-catch-all-error-p f))
        nil
        (progn
          (foreach ln lines (write-line ln f))
          (close f)
          (princ (strcat "\n" (bl2:t "MSG_PDFRUN") ": " pdfpath))
          (setq bl2:s-bgp (bl2:getvar "BACKGROUNDPLOT")
                oldfd (bl2:getvar "FILEDIA"))
          (if (numberp bl2:s-bgp) (bl2:setvar "BACKGROUNDPLOT" 0))
          (if (numberp oldfd) (bl2:setvar "FILEDIA" 0))
          (setq r (vl-catch-all-apply 'vl-cmdf (list "_.-PUBLISH" dsd)))
          (if (numberp oldfd) (bl2:setvar "FILEDIA" oldfd))
          (if (numberp bl2:s-bgp) (bl2:setvar "BACKGROUNDPLOT" bl2:s-bgp))
          (setq bl2:s-bgp nil)
          (bl2:delete-file-quiet dsd)
          (and (not (vl-catch-all-error-p r)) (bl2:valid-pdf-p pdfpath)))))))

;;; Multi-page PDF from Layout Manager: publishes selected layouts (if > 1 selected)
;;; or all layouts in the drawing.
(defun bl2:publish-multipdf (doc / lays sel targets dir pdf ok)
  (if (or (equal (bl2:getvar "DWGTITLED") 0)
          (= (bl2:str (bl2:getvar "DWGPREFIX")) ""))
    (progn (alert (bl2:t "MSG_NOSAVE")) nil)
    (progn
      (setq lays (bl2:ordered-layouts doc)
            sel (bl2:parse-sel bl2:msel (length lays))
            targets (if (> (length sel) 1)
                      (mapcar '(lambda (i) (nth i lays)) sel)
                      lays)
            dir (bl2:dwg-dir)
            pdf (bl2:safe-pdf-path dir (bl2:dwg-base))
            ok (bl2:publish-dsd-layouts doc targets pdf dir))
      (if (not ok)
        (progn (bl2:open-publish doc) nil)
        (progn (princ (strcat "\n" (bl2:t "MSG_PDFOK") ": " pdf)) T)))))

;;; ============================================================================
;;; 8. Direct Model Space Batch Plotter Operations (Page 3 - Shortcut PP)
;;; ============================================================================

(defun bl2:wc-escape (s / i n ch out)
  (setq s (bl2:str s) n (strlen s) i 1 out "")
  (while (<= i n)
    (setq ch (substr s i 1))
    (if (vl-string-search ch "#@.*?~[],`")
      (setq out (strcat out "`" ch))
      (setq out (strcat out ch)))
    (setq i (1+ i)))
  out)

(defun bl2:block-dxf2-filter (blkname / u ss i en ed raw obj pat lst)
  (setq u (strcase (bl2:trim blkname)))
  (if (= u "")
    ""
    (progn
      (setq lst (list (bl2:wc-escape (bl2:trim blkname)))
            ss (ssget "_X" '((0 . "INSERT") (410 . "Model")))
            i 0)
      (if ss
        (repeat (sslength ss)
          (setq en (ssname ss i)
                i (1+ i)
                ed (entget en)
                raw (bl2:str (cdr (assoc 2 ed)))
                obj (vlax-ename->vla-object en))
          (if (and (/= raw "")
                   (= (strcase (bl2:effname obj)) u)
                   (not (bl2:pos (strcase raw) (mapcar 'strcase lst))))
            (setq lst (cons (bl2:wc-escape raw) lst)))))
      (setq pat (car lst))
      (foreach x (cdr lst)
        (setq pat (strcat pat "," x)))
      pat)))

(defun bl2:mp-ssget-filter (method blkname layname / bpat lpat)
  (setq bpat (bl2:block-dxf2-filter blkname)
        lpat (bl2:wc-escape (bl2:trim layname)))
  (cond
    ((= method 0)
     (if (= bpat "")
       nil
       (list '(0 . "INSERT") '(410 . "Model") (cons 2 bpat))))
    ((= method 1)
     (if (= lpat "")
       nil
       (list '(0 . "LWPOLYLINE,POLYLINE") '(410 . "Model") (cons 8 lpat))))
    (T
     (cond
       ((and (/= bpat "") (/= lpat ""))
        (list '(410 . "Model")
              '(-4 . "<OR")
                '(-4 . "<AND") '(0 . "INSERT") (cons 2 bpat) '(-4 . "AND>")
                '(-4 . "<AND") '(0 . "LWPOLYLINE,POLYLINE") (cons 8 lpat) '(-4 . "AND>")
              '(-4 . "OR>")))
       ((/= bpat "")
        (list '(0 . "INSERT") '(410 . "Model") (cons 2 bpat)))
       ((/= lpat "")
        (list '(0 . "LWPOLYLINE,POLYLINE") '(410 . "Model") (cons 8 lpat)))
       (T nil)))))

(defun bl2:mp-valid-frame-p (ed obj method blkname layname / typ elay vcnt)
  (setq typ (strcase (bl2:str (cdr (assoc 0 ed))))
        elay (strcase (bl2:str (cdr (assoc 8 ed))))
        vcnt (bl2:first (list (cdr (assoc 90 ed)) 4)))
  (cond
    ((= method 0)
     (and (= typ "INSERT")
          (/= blkname "")
          (= (strcase (bl2:effname obj)) blkname)))
    ((= method 1)
     (and (member typ '("LWPOLYLINE" "POLYLINE"))
          (/= layname "")
          (= elay layname)
          (or (/= typ "LWPOLYLINE") (>= vcnt 4))))
    (T
     (or (and (= typ "INSERT")
              (/= blkname "")
              (= (strcase (bl2:effname obj)) blkname))
         (and (member typ '("LWPOLYLINE" "POLYLINE"))
              (/= layname "")
              (= elay layname)
              (or (/= typ "LWPOLYLINE") (>= vcnt 4)))))))

(defun bl2:mp-collect-frames (opt force-all / method blkname layname allp flt ss i en ed obj b out)
  (setq method (bl2:first (list (bl2:aget opt 'mp_method) 0))
        blkname (strcase (bl2:trim (bl2:aget opt 'block)))
        layname (strcase (bl2:trim (bl2:aget opt 'mp_layer)))
        allp (or force-all (bl2:aget opt 'mp_all))
        flt (bl2:mp-ssget-filter method blkname layname))
  (if flt
    (progn
      (if (and (not force-all) (= (bl2:getvar "TILEMODE") 0))
        (bl2:setvar "TILEMODE" 1))
      (if allp
        (setq ss (ssget "_X" flt))
        (progn
          (princ (strcat "\n" (bl2:t "MSG_SELFRM") "..."))
          (setq ss (ssget flt))))
      (if ss
        (progn
          (setq i 0)
          (repeat (sslength ss)
            (setq en (ssname ss i)
                  i (1+ i)
                  ed (entget en)
                  obj (vlax-ename->vla-object en))
            (if (bl2:mp-valid-frame-p ed obj method blkname layname)
              (if (setq b (bl2:bounds obj))
                (setq out (cons (list (cons 'obj obj)
                                      (cons 'handle (bl2:str (bl2:get obj 'Handle)))
                                      (cons 'bounds b)
                                      (cons 'attrs (if (= (strcase (bl2:str (cdr (assoc 0 ed)))) "INSERT")
                                                     (bl2:attrs obj)
                                                     nil)))
                                out)))))))))
  (reverse out))

(defun bl2:mp-sort-frames (frames sortmode / wsum tol)
  (cond
    ((or (null frames) (= sortmode 0)) frames)
    ((= sortmode 1) (bl2:order frames nil))
    ((= sortmode 2) (bl2:order frames T))
    (T
     (setq wsum 0.0)
     (foreach f frames (setq wsum (+ wsum (cadr (bl2:aget f 'bounds)))))
     (setq tol (max 1e-6 (* 0.04 (/ wsum (max 1 (length frames))))))
     (vl-sort frames
       (function
         (lambda (a b / ba bb ca cb xa xb ya yb)
           (setq ba (bl2:aget a 'bounds) bb (bl2:aget b 'bounds)
                 ca (car ba) cb (car bb)
                 xa (car ca) xb (car cb)
                 ya (cadr ca) yb (cadr cb))
           (cond
             ((> (abs (- xa xb)) tol) (< xa xb))
             ((/= ya yb) (> ya yb))
             (T (< (bl2:str (bl2:aget a 'handle)) (bl2:str (bl2:aget b 'handle)))))))))))

;;; Smart PDF name: <DWG name>_<attribute value | 3-digit number>, unique
(defun bl2:mp-name (base idx frm tag used / val nm)
  (setq val (if (/= tag "")
              (bl2:trim (cdr (bl2:assoc-ci tag (bl2:aget frm 'attrs))))
              "")
        nm (bl2:clean-name (strcat base "_" (if (/= val "") val (bl2:pad idx 3)))))
  (if (= nm "") (setq nm (strcat "Plot_" (bl2:pad idx 3))))
  (while (member (strcase nm) used)
    (setq nm (strcat nm "_" (itoa idx))))
  nm)

;;; Pick a working AutoCAD PDF (.pc3) device and matching media for `sheet`
(defun bl2:pick-pdf-device (lay preferred sheet devs / cands hit mp)
  (setq cands (bl2:pdf-candidates preferred devs))
  (foreach c cands
    (if (null hit)
      (if (not (vl-catch-all-error-p (vl-catch-all-apply 'vla-put-ConfigName (list lay c))))
        (progn
          (vl-catch-all-apply 'vla-RefreshPlotDeviceInfo (list lay))
          (setq mp (bl2:media-pick lay sheet))
          (if mp
            (setq hit (list c (car mp) (cadr mp))))))))
  hit)

;;; Configure Model layout window, rotation, scale and plot style for one frame
(defun bl2:mp-config-window (mlay pmin pmax rot fitp num den ctb / d1 d2 ll ur)
  (setq d1 (trans (list (car pmin) (cadr pmin) 0.0) 0 2)
        d2 (trans (list (car pmax) (cadr pmax) 0.0) 0 2)
        ll (bl2:2d-pt (min (car d1) (car d2)) (min (cadr d1) (cadr d2)))
        ur (bl2:2d-pt (max (car d1) (car d2)) (max (cadr d1) (cadr d2))))
  (bl2:put mlay 'PaperUnits 1)
  (bl2:put mlay 'PlotRotation rot)
  (if (vl-catch-all-error-p
        (vl-catch-all-apply 'vla-SetWindowToPlot (list mlay ll ur)))
    (vl-catch-all-apply 'vla-SetWindowToPlot
      (list mlay (vlax-make-variant ll) (vlax-make-variant ur))))
  (bl2:put mlay 'PlotType 4)
  (if fitp
    (progn
      (bl2:put mlay 'UseStandardScale :vlax-true)
      (bl2:put mlay 'StandardScale 0))
    (progn
      (bl2:put mlay 'UseStandardScale :vlax-false)
      (vl-catch-all-apply 'vla-SetCustomScale (list mlay (* 1.0 num) (* 1.0 den)))))
  (if (bl2:ctb-usable-p ctb)
    (progn
      (bl2:put mlay 'PlotWithPlotStyles :vlax-true)
      (bl2:put mlay 'StyleSheet (bl2:resolve-ctb-file ctb)))
    (bl2:put mlay 'PlotWithPlotStyles :vlax-false))
  (bl2:put mlay 'PlotWithLineweights :vlax-true)
  (bl2:put mlay 'CenterPlot :vlax-true)
  (vl-catch-all-apply 'vla-RefreshPlotDeviceInfo (list mlay)))

;;; Command-line -PLOT fallback when ActiveX PlotToFile produces 0 bytes
(defun bl2:cmd-plot-window (mlay pmin pmax rot fitp num den ctb pdfpath / dev media ori scl usectb ctbarg oldfd r)
  (setq dev (bl2:str (bl2:get mlay 'ConfigName))
        media (bl2:str (bl2:get mlay 'CanonicalMediaName))
        ori (if (= rot 1) "_L" "_P")
        scl (if fitp "_F" (strcat (rtos num 2 4) "=" (rtos den 2 4)))
        usectb (if (bl2:ctb-usable-p ctb) "_Y" "_N")
        ctbarg (if (bl2:ctb-usable-p ctb) (bl2:resolve-ctb-file ctb) ".")
        oldfd (bl2:getvar "FILEDIA"))
  (bl2:delete-file-quiet pdfpath)
  (if (numberp oldfd) (bl2:setvar "FILEDIA" 0))
  (setq r (vl-catch-all-apply 'vl-cmdf
            (list "_.-PLOT" "_Y" "Model" dev media "_M" ori "_N"
                  "_W" (trans (list (car pmin) (cadr pmin) 0.0) 0 1)
                       (trans (list (car pmax) (cadr pmax) 0.0) 0 1)
                  scl "_C" usectb ctbarg "_Y" "_A" pdfpath "_N" "_Y")))
  (if (numberp oldfd) (bl2:setvar "FILEDIA" oldfd))
  (and (not (vl-catch-all-error-p r)) (bl2:valid-pdf-p pdfpath)))

;;; Plot a single frame window to `pdfpath`, verifying non-zero file size and
;;; retrying fallback PDF .pc3 drivers + command-line -PLOT if needed.
(defun bl2:mp-plot-one-pdf (mlay plotobj pdfpath preferred sheet devs pmin pmax rot fitp num den ctb /
                            cfg r ok cands mp raw rot2)
  (bl2:delete-file-quiet pdfpath)
  (setq cfg (bl2:str (bl2:get mlay 'ConfigName))
        r (vl-catch-all-apply 'vla-PlotToFile (list plotobj pdfpath cfg)))
  (if (or (vl-catch-all-error-p r) (eq r :vlax-false) (not (bl2:valid-pdf-p pdfpath)))
    (progn
      (bl2:delete-file-quiet pdfpath)
      (setq r (vl-catch-all-apply 'vla-PlotToFile (list plotobj pdfpath)))))
  (setq ok (bl2:valid-pdf-p pdfpath))
  ;; Fallback across all candidate AutoCAD PDF .pc3 devices
  (if (not ok)
    (progn
      (setq cands (bl2:pdf-candidates preferred devs))
      (foreach fb cands
        (if (not ok)
          (if (not (vl-catch-all-error-p (vl-catch-all-apply 'vla-put-ConfigName (list mlay fb))))
            (progn
              (vl-catch-all-apply 'vla-RefreshPlotDeviceInfo (list mlay))
              (setq mp (bl2:media-pick mlay sheet))
              (if mp
                (progn
                  (bl2:put mlay 'CanonicalMediaName (car mp))
                  (setq raw (bl2:paper-size mlay)
                        rot2 (if raw
                               (if (/= (= rot 1) (>= (car raw) (cadr raw))) 1 0)
                               rot))
                  (bl2:mp-config-window mlay pmin pmax rot2 fitp num den ctb)
                  (bl2:delete-file-quiet pdfpath)
                  (setq r (vl-catch-all-apply 'vla-PlotToFile (list plotobj pdfpath fb)))
                  (if (or (vl-catch-all-error-p r) (eq r :vlax-false) (not (bl2:valid-pdf-p pdfpath)))
                    (progn
                      (bl2:delete-file-quiet pdfpath)
                      (setq r (vl-catch-all-apply 'vla-PlotToFile (list plotobj pdfpath)))))
                  (setq ok (bl2:valid-pdf-p pdfpath))))))))))
  ;; Final fallback: synchronous command-line -PLOT
  (if (not ok)
    (setq ok (bl2:cmd-plot-window mlay pmin pmax rot fitp num den ctb pdfpath)))
  (if (not ok) (bl2:delete-file-quiet pdfpath))
  ok)

;;; Plots every frame (model layout already configured). Returns plotted count.
(defun bl2:mp-run-frames (acad doc opt mlay plotobj frames pdfmode / printer sheet orient fitp num den
                          ctb savedir raw cnt idx bb bw bh pmin pmax land rot pdfpath r errs used base tag nm ok)
  (setq printer (bl2:str (bl2:aget opt 'device))
        sheet (bl2:str (bl2:aget opt 'mp_sheet))
        orient (bl2:str (bl2:aget opt 'mp_orient))
        fitp (bl2:aget opt 'mp_fit)
        num (max 1e-6 (bl2:first (list (bl2:aget opt 'mp_num) 1.0)))
        den (max 1e-6 (bl2:first (list (bl2:aget opt 'mp_den) 1.0)))
        ctb (bl2:trim (bl2:aget opt 'mp_ctb))
        savedir (bl2:trim (bl2:aget opt 'mp_dir))
        base (bl2:dwg-base)
        tag (bl2:trim (bl2:aget opt 'attrtag))
        raw (bl2:paper-size mlay)
        cnt 0
        idx 0)
  (if (= savedir "") (setq savedir (bl2:dwg-dir)))
  (foreach f frames
    (setq idx (1+ idx)
          bb (bl2:aget f 'bounds)
          bw (cadr bb)
          bh (caddr bb)
          pmin (nth 3 bb)
          pmax (nth 4 bb)
          land (cond ((= orient "Landscape") T)
                     ((= orient "Portrait") nil)
                     (T (>= bw bh)))
          raw (bl2:paper-size mlay)
          rot (if raw
                (if (/= land (>= (car raw) (cadr raw))) 1 0)
                (if land 1 0)))
    (vl-catch-all-apply 'vla-ZoomWindow
      (list acad
            (vlax-3d-point (list (car pmin) (cadr pmin) 0.0))
            (vlax-3d-point (list (car pmax) (cadr pmax) 0.0))))
    (bl2:mp-config-window mlay pmin pmax rot fitp num den ctb)
    (if plotobj
      (if pdfmode
        (progn
          (setq nm (bl2:mp-name base idx f tag used)
                used (cons (strcase nm) used)
                pdfpath (bl2:safe-pdf-path savedir nm)
                ok (bl2:mp-plot-one-pdf mlay plotobj pdfpath printer sheet bl2:devlist
                                        pmin pmax rot fitp num den ctb))
          (if ok
            (progn
              (setq bl2:last-pdf pdfpath)
              (princ (strcat "\n" (bl2:t "MSG_PDFOK") ": " pdfpath))
              (setq cnt (1+ cnt)))
            (setq errs (cons (strcat pdfpath ": " (bl2:t "MSG_PLOTERR")) errs))))
        (progn
          (setq r (vl-catch-all-apply 'vla-PlotToDevice (list plotobj (bl2:get mlay 'ConfigName))))
          (if (or (vl-catch-all-error-p r) (eq r :vlax-false))
            (setq r (vl-catch-all-apply 'vla-PlotToDevice (list plotobj))))
          (if (or (vl-catch-all-error-p r) (eq r :vlax-false))
            (setq errs (cons (strcat "#" (itoa idx) ": " (bl2:errmsg r)) errs))
            (setq cnt (1+ cnt)))))
      (setq cnt (1+ cnt))))
  (if errs
    (bl2:write-log "Model plot"
      (cons (strcat (bl2:t "MSG_PLOTCNT") ": " (itoa cnt) "/" (itoa (length frames)))
            (reverse errs))))
  cnt)

;;; Clean up any temporary __BL2MP_* layouts created for single-file PDF export
(defun bl2:cleanup-temp-mp-layouts (doc / layouts safe o junk)
  (setq layouts (vla-get-Layouts doc))
  (vlax-for o layouts
    (if (wcmatch (strcase (vla-get-Name o)) "__BL2MP_*")
      (setq junk (cons o junk))
      (if (and (null safe) (/= (strcase (vla-get-Name o)) "MODEL"))
        (setq safe (vla-get-Name o)))))
  (if junk
    (progn
      (if safe
        (progn
          (setvar "TILEMODE" 0)
          (vl-catch-all-apply 'setvar (list "CTAB" safe))))
      (foreach o junk
        (vl-catch-all-apply 'vla-Delete (list o))))))

;;; Single multi-page PDF export from Model Space frames:
;;; Creates temporary fitted layouts for each frame, publishes one combined PDF
;;; via DSD + -PUBLISH, cleans up the temporary layouts, and falls back to
;;; individual PDF files if -PUBLISH is unavailable.
(defun bl2:mp-export-single-pdf (acad doc opt mlay plotobj frames savedir pdfdev /
                                 layouts tmpopt idx itm nm res tmplays pdfpath ok)
  (if (or (equal (bl2:getvar "DWGTITLED") 0)
          (= (bl2:str (bl2:getvar "DWGPREFIX")) ""))
    (bl2:mp-run-frames acad doc opt mlay plotobj frames T)
    (progn
      (bl2:cleanup-temp-mp-layouts doc)
      (setq layouts (vla-get-Layouts doc)
            tmpopt (bl2:aset opt 'sheet (bl2:aget opt 'mp_sheet))
            tmpopt (bl2:aset tmpopt 'orient (bl2:aget opt 'mp_orient))
            tmpopt (bl2:aset tmpopt 'device pdfdev)
            tmpopt (bl2:aset tmpopt 'ctb (bl2:aget opt 'mp_ctb))
            tmpopt (bl2:aset tmpopt 'margin 0.0)
            tmpopt (bl2:aset tmpopt 'lw T)
            tmpopt (bl2:aset tmpopt 'trans nil)
            tmpopt (bl2:aset tmpopt 'label nil)
            bl2:s-lcv (bl2:getvar "LAYOUTCREATEVIEWPORT")
            bl2:s-spf (bl2:getvar "SHOWPAGESETUPFORNEWLAYOUTS")
            bl2:pscache nil
            idx 0
            tmplays nil)
      (if bl2:s-lcv (bl2:setvar "LAYOUTCREATEVIEWPORT" 0))
      (if bl2:s-spf (bl2:setvar "SHOWPAGESETUPFORNEWLAYOUTS" 0))
      (foreach f frames
        (setq idx (1+ idx)
              nm (strcat "__BL2MP_" (bl2:pad idx 3))
              itm (list (cons 'bounds (bl2:aget f 'bounds))
                        (cons 'twist 0.0)
                        (cons 'attrs (bl2:aget f 'attrs))
                        (cons 'block "")
                        (cons 'name nm)
                        (cons 'seq idx))
              res (vl-catch-all-apply 'bl2:create-one (list acad doc layouts itm tmpopt)))
        (if (and (not (vl-catch-all-error-p res)) (car res) (cadr res))
          (setq tmplays (cons (cadr res) tmplays))
          (bl2:cleanup-layout doc layouts nm)))
      (if bl2:s-lcv (bl2:setvar "LAYOUTCREATEVIEWPORT" bl2:s-lcv))
      (if bl2:s-spf (bl2:setvar "SHOWPAGESETUPFORNEWLAYOUTS" bl2:s-spf))
      (setq bl2:s-lcv nil bl2:s-spf nil bl2:pscache nil
            tmplays (reverse tmplays)
            pdfpath (bl2:safe-pdf-path savedir (bl2:dwg-base))
            ok (if tmplays (bl2:publish-dsd-layouts doc tmplays pdfpath savedir) nil))
      (bl2:cleanup-temp-mp-layouts doc)
      (bl2:setvar "TILEMODE" 1)
      (vl-catch-all-apply 'vla-Save (list doc))
      (if ok
        (progn
          (setq bl2:last-pdf pdfpath)
          (princ (strcat "\n" (bl2:t "MSG_PDFOK") ": " pdfpath))
          (length tmplays))
        ;; Fallback to multiple verified PDF files if -PUBLISH failed
        (bl2:mp-run-frames acad doc opt mlay plotobj frames T)))))

(defun bl2:mp-execute (acad doc opt force-pdf / frames mlay plotobj printer sheet ctb copies
                       savedir pdfmode singlep pdfpick mp cnt)
  (setq frames (bl2:mp-sort-frames (bl2:mp-collect-frames opt nil)
                                   (bl2:first (list (bl2:aget opt 'mp_sort) 0)))
        savedir (bl2:trim (bl2:aget opt 'mp_dir))
        pdfmode (if force-pdf T (bl2:is-acad-pdf-pc3 (bl2:str (bl2:aget opt 'device))))
        singlep (bl2:aget opt 'mp_single))
  (if (= savedir "") (setq savedir (bl2:dwg-dir)))
  (cond
    ((null frames)
     (alert (bl2:t "MSG_NOBLK"))
     0)
    ;; make sure the output folder exists when exporting to PDF
    ((and pdfmode (/= savedir "")
          (not (vl-file-directory-p savedir))
          (progn (vl-catch-all-apply 'vl-mkdir (list savedir))
                 (not (vl-file-directory-p savedir))))
     (alert (strcat (bl2:t "MSG_NODIR") ": " savedir))
     0)
    (T
     (if (= (bl2:getvar "TILEMODE") 0) (bl2:setvar "TILEMODE" 1))
     (bl2:put doc 'MSpace :vlax-false)
     (setq bl2:s-bgp (bl2:getvar "BACKGROUNDPLOT"))
     (if (numberp bl2:s-bgp) (bl2:setvar "BACKGROUNDPLOT" 0))
     (setq mlay (vla-get-ActiveLayout doc)
           plotobj (bl2:get doc 'Plot)
           printer (bl2:str (bl2:aget opt 'device))
           sheet (bl2:str (bl2:aget opt 'mp_sheet))
           ctb (bl2:trim (bl2:aget opt 'mp_ctb))
           copies (max 1 (bl2:first (list (bl2:aget opt 'mp_copies) 1)))
           bl2:last-pdf nil)
     (if pdfmode
       (progn
         (setq pdfpick (bl2:pick-pdf-device mlay printer sheet bl2:devlist))
         (if pdfpick
           (setq printer (car pdfpick)
                 mp (list (cadr pdfpick) (caddr pdfpick)))
           (setq mp nil)))
       (progn
         (vl-catch-all-apply 'vla-put-ConfigName (list mlay printer))
         (vl-catch-all-apply 'vla-RefreshPlotDeviceInfo (list mlay))
         (setq mp (bl2:media-pick mlay sheet))))
     (if (null mp)
       (progn
         (alert (strcat (bl2:t "MSG_BADSHT") ": " sheet))
         (setq cnt 0))
       (progn
         (if (not (cadr mp))
           (princ (strcat "\nBL2LA: " (bl2:t "MSG_MEDIAWARN") " (" sheet ")")))
         (bl2:put mlay 'CanonicalMediaName (car mp))
         (bl2:put mlay 'PaperUnits 1)
         (bl2:put mlay 'PlotRotation 0)
         (vl-catch-all-apply 'vla-RefreshPlotDeviceInfo (list mlay))
         (if (bl2:ctb-usable-p ctb)
           (progn
             (bl2:put mlay 'PlotWithPlotStyles :vlax-true)
             (bl2:put mlay 'StyleSheet (bl2:resolve-ctb-file ctb)))
           (bl2:put mlay 'PlotWithPlotStyles :vlax-false))
         (bl2:put mlay 'PlotWithLineweights :vlax-true)
         (if plotobj (bl2:put plotobj 'NumberOfCopies (if pdfmode 1 copies)))
         (if (bl2:nopale-p ctb) (bl2:apply-nopale doc))
         (if (and pdfmode singlep (> (length frames) 1))
           (setq cnt (bl2:mp-export-single-pdf acad doc opt mlay plotobj frames savedir printer))
           (setq cnt (bl2:mp-run-frames acad doc opt mlay plotobj frames pdfmode)))
         (if (bl2:nopale-p ctb) (bl2:restore-nopale))))
     (if (numberp bl2:s-bgp) (bl2:setvar "BACKGROUNDPLOT" bl2:s-bgp))
     (setq bl2:s-bgp nil)
     (if (and pdfmode (> cnt 0) (bl2:aget opt 'mp_openpdf) bl2:last-pdf (findfile bl2:last-pdf))
       (bl2:open-path bl2:last-pdf))
     (princ (strcat "\n" (bl2:t "MSG_PLOTCNT") ": " (itoa cnt) "/" (itoa (length frames))))
     cnt)))

;;; --- Ready-Made Sheet Frame Insertion (A4-A0) on Layer "am-fr" --------------

(defun bl2:fr-unit-mmu (doc ucode / ins)
  (setq ucode (strcase (bl2:trim ucode)))
  (cond
    ((= ucode "MM")   1.0)
    ((= ucode "CM")   10.0)
    ((= ucode "M")    1000.0)
    ((= ucode "INCH") 25.4)
    (T
     (setq ins (bl2:getvar "INSUNITS"))
     (cond
       ((= ins 4) 1.0)
       ((= ins 5) 10.0)
       ((= ins 6) 1000.0)
       ((= ins 1) 25.4)
       ((= ins 2) 304.8)
       (T (bl2:mm-per-unit doc))))))

(defun bl2:fr-unit-tag (doc ucode / mmu)
  (setq ucode (strcase (bl2:trim ucode)))
  (cond
    ((= ucode "MM")   "mm")
    ((= ucode "CM")   "cm")
    ((= ucode "M")    "m")
    ((= ucode "INCH") "in")
    (T
     (setq mmu (bl2:fr-unit-mmu doc "Auto"))
     (cond
       ((equal mmu 1000.0 1e-3) "m")
       ((equal mmu 10.0 1e-3)   "cm")
       ((equal mmu 25.4 1e-3)   "in")
       ((equal mmu 304.8 1e-3)  "ft")
       (T "mm")))))

(defun bl2:fr-dims (doc opt / sz sname scval ori ucode raw mmu utag mx mn w h)
  (setq sz (bl2:first (list (bl2:aget opt 'fr_sheet) "A3"))
        sname (bl2:first (list (bl2:aget opt 'fr_scale) "1:100"))
        scval (bl2:scale-val sname)
        ori (bl2:first (list (bl2:aget opt 'fr_orient) "Landscape"))
        ucode (bl2:first (list (bl2:aget opt 'fr_unit) "m"))
        raw (bl2:sheet-dims sz)
        mmu (bl2:fr-unit-mmu doc ucode)
        utag (bl2:fr-unit-tag doc ucode))
  (if (null raw) (setq raw '(420.0 297.0)))
  (setq mx (* (/ (max (car raw) (cadr raw)) mmu) scval)
        mn (* (/ (min (car raw) (cadr raw)) mmu) scval)
        w (if (= ori "Portrait") mn mx)
        h (if (= ori "Portrait") mx mn))
  (list w h mmu utag sz ori sname scval))

(defun bl2:ensure-frame-layer (doc / layers lyr)
  (setq layers (vla-get-Layers doc)
        lyr (vl-catch-all-apply 'vla-Item (list layers "am-fr")))
  (if (or (vl-catch-all-error-p lyr) (null lyr))
    (setq lyr (vl-catch-all-apply 'vla-Add (list layers "am-fr"))))
  (if (and lyr (not (vl-catch-all-error-p lyr)))
    (progn
      ;; Black/White (Color 7) instead of Green
      (bl2:put lyr 'Color 7)
      (bl2:put lyr 'LayerOn :vlax-true)
      (bl2:put lyr 'Freeze :vlax-false)
      (bl2:put lyr 'Lock :vlax-false)
      (bl2:put lyr 'Plottable :vlax-true)))
  "am-fr")

(defun bl2:add-rect-lwpoly (space x1 y1 x2 y2 layname gwidth / sa pl)
  (setq sa (vlax-make-safearray vlax-vbDouble '(0 . 7)))
  (vlax-safearray-fill sa (list (* 1.0 x1) (* 1.0 y1)
                                (* 1.0 x2) (* 1.0 y1)
                                (* 1.0 x2) (* 1.0 y2)
                                (* 1.0 x1) (* 1.0 y2)))
  (setq pl (vl-catch-all-apply 'vla-AddLightWeightPolyline (list space sa)))
  (if (and pl (not (vl-catch-all-error-p pl)))
    (progn
      (vla-put-Closed pl :vlax-true)
      (bl2:put pl 'Layer layname)
      (if (and (numberp gwidth) (> gwidth 0.0))
        (bl2:put pl 'ConstantWidth (* 1.0 gwidth)))
      pl)
    nil))

(defun bl2:add-seg-lwpoly (space x1 y1 x2 y2 layname gwidth / sa pl)
  (setq sa (vlax-make-safearray vlax-vbDouble '(0 . 3)))
  (vlax-safearray-fill sa (list (* 1.0 x1) (* 1.0 y1)
                                (* 1.0 x2) (* 1.0 y2)))
  (setq pl (vl-catch-all-apply 'vla-AddLightWeightPolyline (list space sa)))
  (if (and pl (not (vl-catch-all-error-p pl)))
    (progn
      (bl2:put pl 'Layer layname)
      (if (and (numberp gwidth) (> gwidth 0.0))
        (bl2:put pl 'ConstantWidth (* 1.0 gwidth)))
      pl)
    nil))

;;; Draw inner frame (with bold Global Width) + 10% Info Strip (Right, Left, or Bottom)
(defun bl2:draw-frame-interior (space ox oy w h infopos layname / mrg gw gw2 ix1 iy1 ix2 iy2 iw ih sw sh sx sy r)
  (setq mrg (* 0.015 (min w h))
        ;; Bold Global Width (ConstantWidth) for the inner frame
        gw  (* 0.0045 (min w h))
        gw2 (* 0.0020 (min w h))
        ix1 (+ ox mrg)
        iy1 (+ oy mrg)
        ix2 (- (+ ox w) mrg)
        iy2 (- (+ oy h) mrg)
        iw  (- ix2 ix1)
        ih  (- iy2 iy1)
        infopos (strcase (bl2:trim infopos)))
  (if (and (> iw 0.0) (> ih 0.0))
    (progn
      ;; 1. Bold inner frame rectangle with larger Global Width
      (bl2:add-rect-lwpoly space ix1 iy1 ix2 iy2 layname gw)
      ;; 2. 10% Info Strip (Right, Left, or Bottom)
      (cond
        ((= infopos "RIGHT")
         (setq sw (* 0.10 w)
               sx (- ix2 sw))
         (if (> sx ix1)
           (progn
             (bl2:add-seg-lwpoly space sx iy1 sx iy2 layname gw)
             (foreach r '(0.18 0.36 0.56 0.78)
               (bl2:add-seg-lwpoly space sx (+ iy1 (* r ih)) ix2 (+ iy1 (* r ih)) layname gw2)))))
        ((= infopos "LEFT")
         (setq sw (* 0.10 w)
               sx (+ ix1 sw))
         (if (< sx ix2)
           (progn
             (bl2:add-seg-lwpoly space sx iy1 sx iy2 layname gw)
             (foreach r '(0.18 0.36 0.56 0.78)
               (bl2:add-seg-lwpoly space ix1 (+ iy1 (* r ih)) sx (+ iy1 (* r ih)) layname gw2)))))
        ((= infopos "BOTTOM")
         (setq sh (* 0.10 h)
               sy (+ iy1 sh))
         (if (< sy iy2)
           (progn
             (bl2:add-seg-lwpoly space ix1 sy ix2 sy layname gw)
             (foreach r '(0.20 0.45 0.72)
               (bl2:add-seg-lwpoly space (+ ix1 (* r iw)) iy1 (+ ix1 (* r iw)) sy layname gw2)))))))))

(defun bl2:ensure-frame-block (doc sz ori utag sname infopos w h layname / itag sctag bname blocks blk)
  (setq itag (cond ((= (strcase infopos) "RIGHT") "R10")
                   ((= (strcase infopos) "LEFT")  "L10")
                   ((= (strcase infopos) "BOTTOM") "B10")
                   (T "N"))
        sctag (vl-string-translate ":" "_" (bl2:str sname))
        bname (strcat "AM_FR_" (strcase sz) "_" (if (= ori "Portrait") "P" "L")
                      "_" sctag "_" (strcase utag) "_" itag)
        blocks (vla-get-Blocks doc)
        blk (vl-catch-all-apply 'vla-Item (list blocks bname)))
  (if (or (vl-catch-all-error-p blk) (null blk))
    (progn
      (setq blk (vl-catch-all-apply 'vla-Add
                  (list blocks (vlax-3d-point '(0.0 0.0 0.0)) bname)))
      (if (and blk (not (vl-catch-all-error-p blk)))
        (progn
          ;; Outer sheet boundary (0.0 Global Width so bounding box is exact w x h)
          (bl2:add-rect-lwpoly blk 0.0 0.0 w h layname 0.0)
          ;; Bold inner frame + 10% Info Strip
          (bl2:draw-frame-interior blk 0.0 0.0 w h infopos layname)))))
  bname)

(defun bl2:ensure-sub-layer (doc subname col / layers lyr)
  (setq layers (vla-get-Layers doc)
        lyr (vl-catch-all-apply 'vla-Item (list layers subname)))
  (if (or (vl-catch-all-error-p lyr) (null lyr))
    (setq lyr (vl-catch-all-apply 'vla-Add (list layers subname))))
  (if (and lyr (not (vl-catch-all-error-p lyr)))
    (progn
      (bl2:put lyr 'Color col)
      (bl2:put lyr 'LayerOn :vlax-true)
      (bl2:put lyr 'Freeze :vlax-false)
      (bl2:put lyr 'Lock :vlax-false)
      (bl2:put lyr 'Plottable :vlax-true)))
  subname)

(defun bl2:mp-insert-frames (doc / dims w h mmu utag sz ori sname ftype infopos layname sublay bname ms looping pt wpt x y obj cnt lmatch)
  (if (= (bl2:getvar "TILEMODE") 0) (bl2:setvar "TILEMODE" 1))
  (bl2:put doc 'MSpace :vlax-false)
  (setq dims (bl2:fr-dims doc bl2:opt)
        w (nth 0 dims)
        h (nth 1 dims)
        mmu (nth 2 dims)
        utag (nth 3 dims)
        sz (nth 4 dims)
        ori (nth 5 dims)
        sname (nth 6 dims)
        ftype (bl2:first (list (bl2:aget bl2:opt 'fr_type) 1))
        infopos (bl2:first (list (bl2:aget bl2:opt 'fr_info) "Right"))
        layname (bl2:ensure-frame-layer doc)
        ms (vla-get-ModelSpace doc)
        cnt 0
        looping T)
  (if (= ftype 1)
    (setq bname (bl2:ensure-frame-block doc sz ori utag sname infopos w h layname))
    (setq sublay (bl2:ensure-sub-layer doc "am-fr-in" 7)))
  ;; Clean loop that exits immediately on ESC, Enter, or right-click
  (while looping
    (setq pt (vl-catch-all-apply 'getpoint
               (list (strcat "\n" (bl2:t "MSG_PICKFRM") " [" sz " " sname " -> "
                             (rtos w 2 2) "x" (rtos h 2 2) " " utag " | ESC/Enter]: "))))
    (if (or (vl-catch-all-error-p pt) (null pt))
      (setq looping nil)
      (progn
        (setq wpt (trans pt 1 0)
              x (car wpt)
              y (cadr wpt))
        (if (= ftype 1)
          (progn
            (setq obj (vl-catch-all-apply 'vla-InsertBlock
                        (list ms (vlax-3d-point (list x y 0.0)) bname 1.0 1.0 1.0 0.0)))
            (if (and obj (not (vl-catch-all-error-p obj)))
              (progn
                (bl2:put obj 'Layer layname)
                (setq cnt (1+ cnt)))))
          (progn
            (setq obj (bl2:add-rect-lwpoly ms x y (+ x w) (+ y h) layname 0.0))
            (if obj
              (progn
                (bl2:draw-frame-interior ms x y w h infopos sublay)
                (setq cnt (1+ cnt)))))))))
  (if (> cnt 0)
    (progn
      (if (not (bl2:pos-ci layname bl2:laylist))
        (setq bl2:laylist (vl-sort (cons layname bl2:laylist) '<)))
      (setq lmatch (nth (bl2:idx-ci layname bl2:laylist) bl2:laylist)
            bl2:opt (bl2:aset bl2:opt 'mp_sheet sz)
            bl2:opt (bl2:aset bl2:opt 'mp_orient ori))
      (if (= ftype 1)
        (progn
          (if (not (bl2:pos-ci bname bl2:blklist))
            (setq bl2:blklist (vl-sort (cons bname bl2:blklist) '<)))
          (setq bl2:opt (bl2:aset bl2:opt 'block bname)
                bl2:opt (bl2:aset bl2:opt 'mp_method 0)))
        (setq bl2:opt (bl2:aset bl2:opt 'mp_layer lmatch)
              bl2:opt (bl2:aset bl2:opt 'mp_method 1)))
      (setq bl2:mpkey nil)
      (princ (strcat "\n" (bl2:t "MSG_FRMINS") ": " (itoa cnt)))))
  cnt)

;;; ============================================================================
;;; 9. Three-Page Bilingual DCL Generator (`bl2la_dlg`, `bl2la_mgr`, `bl2la_mplot`)
;;; ============================================================================

;;; Small DCL building blocks (each returns a string)
(defun bl2:d-t (k w)
  (strcat ": text { key = \"" k "\"; width = " (itoa w) "; }\n"))

(defun bl2:d-p (k w)
  (strcat ": popup_list { key = \"" k "\"; width = " (itoa w) "; }\n"))

(defun bl2:d-e (k w)
  (strcat ": edit_box { key = \"" k "\"; width = " (itoa w) "; }\n"))

(defun bl2:d-g (k)
  (strcat ": toggle { key = \"" k "\"; label = \"\"; }\n"))

(defun bl2:d-b (k lbl w extra)
  (strcat ": button { key = \"" k "\"; label = \"" lbl "\"; width = " (itoa w) ";" extra " }\n"))

(defun bl2:d-r (k lbl)
  (strcat ": radio_button { key = \"" k "\"; label = \"" lbl "\"; }\n"))

(defun bl2:d-row (items)
  (strcat ": row {\n" (apply 'strcat items) "}\n"))

(defun bl2:d-crow (items)
  (strcat ": row {\n alignment = centered;\n fixed_width = true;\n" (apply 'strcat items) "}\n"))

(defun bl2:d-col (items)
  (strcat ": column {\n" (apply 'strcat items) "}\n"))

(defun bl2:d-lbox (lbl items)
  (strcat ": boxed_column {\n label = \"" lbl "\";\n" (apply 'strcat items) "}\n"))

(defun bl2:d-radrow (k items)
  (strcat ": radio_row {\n key = \"" k "\";\n" (apply 'strcat items) "}\n"))

(defun bl2:d-radcol (k items)
  (strcat ": radio_column {\n key = \"" k "\";\n" (apply 'strcat items) "}\n"))

(defun bl2:d-dialog (name key label items)
  (strcat name " : dialog {\n key = \"" key "\";\n label = \"" label "\";\n"
          (apply 'strcat items) "}\n"))

(defun bl2:dcl-p1 (/ singlep)
  (setq singlep (= (bl2:first (list (bl2:aget bl2:opt 'tb_mode) 0)) 1))
  (bl2:d-dialog "bl2la_dlg" "d_main" (bl2:t "TITLE")
    (list
      (bl2:d-row
        (list
          (strcat ": column {\n width = 58;\n"
            (bl2:d-lbox (if singlep (bl2:t "GRP_TBCOMP") (bl2:t "GRP_BLOCK"))
              (append
                (list (bl2:d-row
                        (list (bl2:d-t "lbl_frmmode" 7)
                              (bl2:d-radrow "r_frmmode"
                                (list (bl2:d-r "r_frm_many" (bl2:t "R_FRM_MANY"))
                                      (bl2:d-r "r_frm_once" (bl2:t "R_FRM_ONCE")))))))
                (if singlep
                  ;; Separated: Row A for Titleblock & Empty Area, Row B for Plans & Titles (Top/Bottom)
                  (list
                    (bl2:d-row (list (bl2:d-t "lbl_tbgrp1" 13)
                                     (bl2:d-b "b_tb_pick" (bl2:t "BTN_TBPICK") 15 "")
                                     (bl2:d-b "b_tb_area" (bl2:t "BTN_TBAREA") 17 "")
                                     (bl2:d-b "b_tb_clear" (bl2:t "BTN_TBCLEAR") 7 "")))
                    (bl2:d-row (list (bl2:d-t "lbl_tbgrp2" 13)
                                     (bl2:d-b "b_tb_plans" (bl2:t "BTN_TBPLANS") 18 "")
                                     (bl2:d-b "b_tb_add1" (bl2:t "BTN_TBADD1") 8 "")
                                     (bl2:d-p "p_tb_tpos" 14)))
                    (bl2:d-t "tx_tbinfo" 56)
                    (bl2:d-row (list (bl2:d-t "lbl_tbplace" 8) (bl2:d-p "p_tb_place" 47)))
                    (bl2:d-row (list (bl2:d-t "lbl_tbtattr" 7) (bl2:d-p "p_tb_tattr" 19)
                                     (bl2:d-t "lbl_tbtmode" 6) (bl2:d-p "p_tb_tmode" 22)))
                    (bl2:d-row (list (bl2:d-t "lbl_tbtpart" 7) (bl2:d-e "e_tb_tpart" 19)
                                     (bl2:d-t "lbl_tbnpref" 6) (bl2:d-e "e_tb_npref" 22)))
                    (bl2:d-row (list (bl2:d-t "lbl_tbnattr" 7) (bl2:d-p "p_tb_nattr" 19)
                                     (bl2:d-t "lbl_tbnmode" 6) (bl2:d-p "p_tb_nmode" 22))))
                  ;; Normal Mode: Frame drawn on each plan
                  (list
                    (bl2:d-row (list (bl2:d-t "lbl_block" 10) (bl2:d-p "p_block" 32)
                                     (bl2:d-b "b_pick" (bl2:t "BTN_PICK") 12 "")))
                    (bl2:d-t "tx_blkinfo" 56)))))
            (bl2:d-lbox (bl2:t "GRP_SETUP")
              (list (bl2:d-row (list (bl2:d-t "lbl_sheet" 8) (bl2:d-p "p_sheet" 10)
                                     (bl2:d-t "lbl_orient" 7) (bl2:d-p "p_orient" 14)
                                     (bl2:d-t "lbl_margin" 8) (bl2:d-e "e_margin" 6)))
                    (bl2:d-row (list (bl2:d-t "lbl_dev" 7) (bl2:d-p "p_dev" 19)
                                     (bl2:d-t "lbl_ctb" 6) (bl2:d-p "p_ctb" 17)
                                     (bl2:d-b "b_ctb_edit" (bl2:t "BTN_EDITCTB") 6 "")))
                    (bl2:d-row (list (bl2:d-g "t_lw") (bl2:d-t "lbl_lw" 10)
                                     (bl2:d-g "t_trans") (bl2:d-t "lbl_tr" 8)
                                     (bl2:d-g "t_one") (bl2:d-t "lbl_one" 11)
                                     (bl2:d-g "t_automgr") (bl2:d-t "lbl_automgr" 17)))))
            (bl2:d-lbox (bl2:t "GRP_NAMING")
              (list (bl2:d-row (list (bl2:d-t "lbl_order" 6)
                                     (bl2:d-radrow "r_order"
                                       (list (bl2:d-r "r_rtl" (bl2:t "RTL"))
                                             (bl2:d-r "r_ltr" (bl2:t "LTR"))))
                                     (bl2:d-t "lbl_nmode" 7) (bl2:d-p "p_nmode" 23)))
                    (bl2:d-row (list (bl2:d-t "lbl_pref" 8) (bl2:d-e "e_prefix" 6)
                                     (bl2:d-t "lbl_start" 5) (bl2:d-e "e_start" 5)
                                     (bl2:d-t "lbl_digits" 6) (bl2:d-p "p_digits" 9)
                                     (bl2:d-t "lbl_pat" 5) (bl2:d-e "e_pat" 9)))
                    (bl2:d-row (list (bl2:d-t "lbl_attr" 8) (bl2:d-p "p_attr" 47)))))
            (bl2:d-lbox (bl2:t "GRP_LABEL")
              (list (bl2:d-row (list (bl2:d-g "t_label") (bl2:d-t "lbl_tgl_lbl" 14)
                                     (bl2:d-t "lbl_lpos" 5) (bl2:d-p "p_labpos" 14)
                                     (bl2:d-t "lbl_lsrc" 5) (bl2:d-p "p_labsrc" 14)))
                    (bl2:d-row (list (bl2:d-t "lbl_ltxt" 7) (bl2:d-e "e_labtxt" 12)
                                     (bl2:d-t "lbl_lht" 6) (bl2:d-e "e_labht" 5)
                                     (bl2:d-t "lbl_lsty" 5) (bl2:d-p "p_style" 18)))))
            "}\n")
          (strcat ": column {\n width = 44;\n"
            (bl2:d-lbox (bl2:t "GRP_ITEMS")
              (list (strcat ": list_box { key = \"l_items\"; width = 42; height = "
                            (if singlep "10" "8") "; }\n")
                    (bl2:d-row (list (bl2:d-t "lbl_edit" 5) (bl2:d-e "e_custom" 15)
                                     (bl2:d-b "b_apply" (bl2:t "BTN_APPLY") 6 "")
                                     (bl2:d-b "b_clear" (bl2:t "BTN_CLEAR") 5 "")
                                     (bl2:d-b "b_reset" (bl2:t "BTN_RESET") 6 "")))))
            (bl2:d-lbox (bl2:t "GRP_PREV")
              (list (strcat ": image { key = \"pv_img\"; width = 42; height = "
                            (if singlep "10" "9") "; }\n")
                    (bl2:d-t "tx_info" 42)))
            "}\n")))
      (bl2:d-crow
        (list (bl2:d-b "b_help" "?" 4 "")
              (bl2:d-b "b_lang" (bl2:t "BTN_LANG") 8 "")
              (bl2:d-b "b_check" (bl2:t "BTN_CHECK") 11 "")
              (bl2:d-b "b_mgr" (bl2:t "BTN_MGR") 14 "")
              (bl2:d-b "b_mplot" (bl2:t "BTN_MPLOT") 15 "")
              (bl2:d-b "b_ok" (bl2:t "BTN_OK") 22 " height = 2; is_default = true;")
              (bl2:d-b "b_cancel" (bl2:t "BTN_CANCEL") 8 " is_cancel = true;"))))))

(defun bl2:dcl-p2 ()
  (bl2:d-dialog "bl2la_mgr" "d_mgr" (bl2:t "MGR_TITLE")
    (list
      (bl2:d-lbox (bl2:t "MGR_GRP_LIST")
        (list ": list_box { key = \"l_mlays\"; width = 58; height = 10; multiple_select = true; }\n"
              (bl2:d-t "m_tx_count" 58)
              (bl2:d-crow (list (bl2:d-b "b_mup" (bl2:t "BTN_MUP") 10 "")
                                (bl2:d-b "b_mdn" (bl2:t "BTN_MDN") 10 "")
                                (bl2:d-b "b_msort" (bl2:t "BTN_MSORT") 9 "")
                                (bl2:d-b "b_mrev" (bl2:t "BTN_MREV") 9 "")
                                (bl2:d-b "b_mdel" (bl2:t "BTN_MDEL") 10 "")
                                (bl2:d-b "b_mdelall" (bl2:t "BTN_MDELALL") 10 "")))))
      (bl2:d-lbox (bl2:t "MGR_GRP_REN")
        (list (bl2:d-row (list (bl2:d-t "m_lbl_new" 10) (bl2:d-e "e_mname" 13)
                               (bl2:d-b "b_mren" (bl2:t "BTN_MREN") 11 "")
                               (bl2:d-t "m_lbl_pat" 9) (bl2:d-e "e_mpat" 9)
                               (bl2:d-b "b_mrenall" (bl2:t "BTN_MRENALL") 11 "")))))
      (bl2:d-lbox (bl2:t "MGR_GRP_DEV")
        (list (bl2:d-row (list (bl2:d-t "m_lbl_dev" 8) (bl2:d-p "p_mdev" 25)
                               (bl2:d-b "b_mdevone" (bl2:t "BTN_MDEVONE") 12 "")
                               (bl2:d-b "b_mdevall" (bl2:t "BTN_MDEVALL") 12 "")))))
      (bl2:d-lbox (bl2:t "MGR_GRP_PLOT")
        (list (bl2:d-crow (list (bl2:d-b "b_mplotone" (bl2:t "BTN_MPLOTONE") 12 "")
                                (bl2:d-b "b_mplotall" (bl2:t "BTN_MPLOTALL") 14 " is_default = true;")
                                (bl2:d-b "b_mpdf" (bl2:t "BTN_MPDF") 14 "")
                                (bl2:d-b "b_mpublish" (bl2:t "BTN_MPUBLISH") 12 "")
                                (bl2:d-b "b_m_opendir" (bl2:t "BTN_OPENDIR") 10 "")))))
      (bl2:d-crow
        (list (bl2:d-b "b_mhelp" "?" 4 "")
              (bl2:d-b "b_mlang" (bl2:t "BTN_LANG") 9 "")
              (bl2:d-b "b_mback" (bl2:t "BTN_MBACK") 14 "")
              (bl2:d-b "b_m_to_mp" (bl2:t "BTN_MPLOT") 15 "")
              (bl2:d-b "b_mclose" (bl2:t "BTN_MCLOSE") 10 " is_cancel = true;"))))))

(defun bl2:dcl-p3 ()
  (bl2:d-dialog "bl2la_mplot" "d_mplot" (bl2:t "MP_TITLE")
    (list
      (bl2:d-lbox (bl2:t "MP_GRP_SET")
        (list (bl2:d-row (list (bl2:d-t "mp_lbl_dev" 7) (bl2:d-p "p_mp_dev" 21)
                               (bl2:d-t "mp_lbl_sht" 6) (bl2:d-p "p_mp_sheet" 9)))
              (bl2:d-row (list (bl2:d-t "mp_lbl_ctb" 7) (bl2:d-p "p_mp_ctb" 23)
                               (bl2:d-b "b_mp_ctbedit" (bl2:t "BTN_EDITCTB") 6 "")
                               (bl2:d-b "b_mp_ctbadd" (bl2:t "BTN_ADD") 6 "")))))
      (bl2:d-lbox (bl2:t "MP_GRP_MTH")
        (list (bl2:d-row
                (list (bl2:d-radcol "r_mp_method"
                        (list (bl2:d-r "r_mp_blk" (bl2:t "MP_R_BLK"))
                              (bl2:d-r "r_mp_rect" (bl2:t "MP_R_RECT"))
                              (bl2:d-r "r_mp_all" (bl2:t "MP_R_ALL"))))
                      (bl2:d-col
                        (list (bl2:d-row (list (bl2:d-t "mp_lbl_name" 6) (bl2:d-p "p_mp_blk" 17)
                                               (bl2:d-b "b_mp_pickblk" (bl2:t "BTN_PICK") 8 "")))
                              (bl2:d-row (list (bl2:d-t "mp_lbl_lay" 6) (bl2:d-p "p_mp_layer" 17)
                                               (bl2:d-b "b_mp_picklay" (bl2:t "BTN_PICK") 8 "")))
                              (bl2:d-row (list (bl2:d-t "mp_lbl_ori" 7) (bl2:d-p "p_mp_orient" 11)
                                               (bl2:d-g "t_mp_all") (bl2:d-t "mp_lbl_all" 11)))))))
              (bl2:d-row (list (bl2:d-t "mp_lbl_cop" 6) (bl2:d-e "e_mp_copies" 5)
                               (bl2:d-t "mp_tx_found" 32)))))
      (bl2:d-lbox (bl2:t "MP_GRP_SCL")
        (list (bl2:d-row
                (list (bl2:d-radrow "r_mp_scale"
                        (list (bl2:d-r "r_mp_fit" (bl2:t "MP_R_FIT"))
                              (bl2:d-r "r_mp_cust" (bl2:t "MP_R_CUST"))))))
              (bl2:d-row
                (list (bl2:d-t "mp_lbl_scsel" 5) (bl2:d-p "p_mp_scsel" 10)
                      (bl2:d-t "mp_lbl_sc1x" 3) (bl2:d-e "e_mp_scval" 6)
                      (bl2:d-t "mp_lbl_scuni" 7) (bl2:d-p "p_mp_scunit" 11)))))
      (bl2:d-lbox (bl2:t "MP_GRP_FILE")
        (list (bl2:d-row (list (bl2:d-t "mp_lbl_fmode" 8)
                               (bl2:d-radrow "r_mp_fmode"
                                 (list (bl2:d-r "r_mp_single" (bl2:t "MP_R_SINGLE"))
                                       (bl2:d-r "r_mp_multi" (bl2:t "MP_R_MULTI"))))))
              (bl2:d-row (list (bl2:d-t "mp_lbl_save" 6)
                               (bl2:d-e "e_mp_dir" 24)
                               (bl2:d-b "b_mp_dir" "..." 4 "")
                               (bl2:d-b "b_mp_opendir" (bl2:t "BTN_OPENDIR") 10 "")))
              (bl2:d-row (list (bl2:d-g "t_mp_openpdf") (bl2:d-t "mp_lbl_openpdf" 38)))))
      (bl2:d-lbox (bl2:t "MP_GRP_SORT")
        (list (bl2:d-radrow "r_mp_sort"
                (list (bl2:d-r "r_mp_s_norm" (bl2:t "MP_S_NORM"))
                      (bl2:d-r "r_mp_s_ltr" (bl2:t "MP_S_LTR"))
                      (bl2:d-r "r_mp_s_rtl" (bl2:t "MP_S_RTL"))
                      (bl2:d-r "r_mp_s_ttb" (bl2:t "MP_S_TTB"))))))
      (bl2:d-lbox (bl2:t "MP_GRP_FRM")
        (list (bl2:d-row (list (bl2:d-t "mp_lbl_fsht" 5) (bl2:d-p "p_fr_sheet" 8)
                               (bl2:d-t "mp_lbl_fscl" 5) (bl2:d-p "p_fr_scale" 9)
                               (bl2:d-t "mp_lbl_funit" 5) (bl2:d-p "p_fr_unit" 10)))
              (bl2:d-row (list (bl2:d-t "mp_lbl_fori" 5) (bl2:d-p "p_fr_orient" 9)
                               (bl2:d-t "mp_lbl_finfo" 8) (bl2:d-p "p_fr_info" 10)
                               (bl2:d-b "b_fr_ins" (bl2:t "BTN_FR_INS") 11 "")))
              (bl2:d-row (list (bl2:d-radrow "r_fr_type"
                                 (list (bl2:d-r "r_fr_blk" (bl2:t "MP_R_FBLK"))
                                       (bl2:d-r "r_fr_poly" (bl2:t "MP_R_FPOLY"))))
                               (bl2:d-t "mp_tx_frinfo" 26)))))
      (bl2:d-crow
        (list (bl2:d-b "b_mp_run" (bl2:t "BTN_MP_RUN") 16 " height = 2; is_default = true;")
              (bl2:d-b "b_mp_pdf" (bl2:t "BTN_MP_PDF") 13 " height = 2;")
              (bl2:d-b "b_mp_close" (bl2:t "BTN_MCLOSE") 9 " height = 2; is_cancel = true;")))
      (bl2:d-crow
        (list (bl2:d-b "b_mp_help" "?" 4 "")
              (bl2:d-b "b_mp_lang" (bl2:t "BTN_LANG") 8 "")
              (bl2:d-b "b_mp_p1" (bl2:t "BTN_MBACK") 13 "")
              (bl2:d-b "b_mp_p2" (bl2:t "BTN_MGR") 13 ""))))))

(defun bl2:dcl-content ()
  (strcat (bl2:dcl-p1) (bl2:dcl-p2) (bl2:dcl-p3)))

(defun bl2:write-dcl (/ dir path f)
  (setq path (vl-catch-all-apply 'vl-filename-mktemp (list "bl2la.dcl")))
  (if (or (vl-catch-all-error-p path) (null path) (= path ""))
    (progn
      (setq dir (bl2:str (bl2:getvar "TEMPPREFIX")))
      (if (= dir "") (setq dir (bl2:str (getenv "TEMP"))))
      (while (and (> (strlen dir) 1) (member (substr dir (strlen dir) 1) '("\\" "/")))
        (setq dir (substr dir 1 (1- (strlen dir)))))
      (setq path (strcat dir "\\bl2la_ui.dcl"))))
  (setq f (open path "w"))
  (if f
    (progn
      (write-line (bl2:dcl-content) f)
      (close f)
      path)
    nil))

(defun bl2:tile-set (k v)
  (vl-catch-all-apply 'set_tile (list k (bl2:str v))))

(defun bl2:tile-get (k / r)
  (setq r (vl-catch-all-apply 'get_tile (list k)))
  (if (vl-catch-all-error-p r) "" (bl2:str r)))

(defun bl2:tile-mode (k m)
  (vl-catch-all-apply 'mode_tile (list k m)))

(defun bl2:fill-list (k lst idx)
  (start_list k)
  (foreach s lst (add_list (bl2:str s)))
  (end_list)
  (bl2:tile-set k (itoa (max 0 idx))))

(defun bl2:fill-list-multi (k lst idxs)
  (start_list k)
  (foreach s lst (add_list (bl2:str s)))
  (end_list)
  (bl2:tile-set k (bl2:sel-str idxs)))

;;; ============================================================================
;;; 10. Page 1 Controller: Main Creator Dialog (`bl2la_dlg`)
;;; ============================================================================

(defun bl2:apply-labels ()
  (bl2:tile-set "d_main"      (bl2:t "TITLE"))
  (bl2:tile-set "lbl_frmmode" (bl2:t "LBL_FRMMODE"))
  (bl2:tile-set "lbl_block"   (bl2:t "LBL_BLOCK"))
  (bl2:tile-set "lbl_sheet"   (bl2:t "LBL_SHEET"))
  (bl2:tile-set "lbl_orient"  (bl2:t "LBL_ORIENT"))
  (bl2:tile-set "lbl_dev"     (bl2:t "LBL_DEV"))
  (bl2:tile-set "lbl_ctb"     (bl2:t "MP_LBL_CTB"))
  (bl2:tile-set "lbl_margin"  (bl2:t "LBL_MARGIN"))
  (bl2:tile-set "lbl_lw"      (bl2:t "TGL_LW"))
  (bl2:tile-set "lbl_tr"      (bl2:t "TGL_TR"))
  (bl2:tile-set "lbl_one"     (bl2:t "TGL_ONE"))
  (bl2:tile-set "lbl_automgr" (bl2:t "TGL_AUTOMGR"))
  (bl2:tile-set "lbl_order"   (bl2:t "LBL_ORDER"))
  (bl2:tile-set "lbl_nmode"   (bl2:t "LBL_NMODE"))
  (bl2:tile-set "lbl_pref"    (bl2:t "LBL_PREF"))
  (bl2:tile-set "lbl_start"   (bl2:t "LBL_START"))
  (bl2:tile-set "lbl_digits"  (bl2:t "LBL_DIGITS"))
  (bl2:tile-set "lbl_attr"    (bl2:t "LBL_ATTR"))
  (bl2:tile-set "lbl_pat"     (bl2:t "LBL_PAT"))
  (bl2:tile-set "lbl_tgl_lbl" (bl2:t "TGL_LBL"))
  (bl2:tile-set "lbl_lpos"    (bl2:t "LBL_LPOS"))
  (bl2:tile-set "lbl_lsrc"    (bl2:t "LBL_LSRC"))
  (bl2:tile-set "lbl_ltxt"    (bl2:t "LBL_LTXT"))
  (bl2:tile-set "lbl_lht"     (bl2:t "LBL_LHT"))
  (bl2:tile-set "lbl_lsty"    (bl2:t "LBL_LSTY"))
  (bl2:tile-set "lbl_edit"    (bl2:t "LBL_EDIT"))
  (bl2:fill-list "p_orient"
                 (list (bl2:t "AUTO") (bl2:t "LAND") (bl2:t "PORT"))
                 (bl2:idx (bl2:aget bl2:opt 'orient) '("Auto" "Landscape" "Portrait")))
  (bl2:tile-set "lbl_tbgrp1"  (bl2:t "LBL_TBGRP1"))
  (bl2:tile-set "lbl_tbgrp2"  (bl2:t "LBL_TBGRP2"))
  (bl2:tile-set "lbl_tbplace" (bl2:t "LBL_TBPLACE"))
  (bl2:tile-set "lbl_tbtattr" (bl2:t "LBL_TBTATTR"))
  (bl2:tile-set "lbl_tbtmode" (bl2:t "LBL_TBTMODE"))
  (bl2:tile-set "lbl_tbtpart" (bl2:t "LBL_TBTPART"))
  (bl2:tile-set "lbl_tbnattr" (bl2:t "LBL_TBNATTR"))
  (bl2:tile-set "lbl_tbnmode" (bl2:t "LBL_TBNMODE"))
  (bl2:tile-set "lbl_tbnpref" (bl2:t "LBL_TBNPREF"))
  (bl2:fill-list "p_tb_tpos"
                 (list (bl2:t "TPOS_AUTO") (bl2:t "TPOS_TOP") (bl2:t "TPOS_BOT"))
                 (bl2:first (list (bl2:aget bl2:opt 'tb_tpos) 0)))
  (bl2:fill-list "p_tb_place"
                 (list (bl2:t "TBP_LAYOUT") (bl2:t "TBP_MSOVER") (bl2:t "TBP_MSROW"))
                 (min 2 (max 0 (bl2:first (list (bl2:aget bl2:opt 'tb_place) 0)))))
  (bl2:fill-list "p_tb_tmode"
                 (list (bl2:t "TBM_FULL") (bl2:t "TBM_PART") (bl2:t "TBM_PAT"))
                 (bl2:first (list (bl2:aget bl2:opt 'tb_tmode) 1)))
  (bl2:fill-list "p_tb_nmode"
                 (list (bl2:t "TBN_CONT") (bl2:t "TBN_SEQ") (bl2:t "TBN_OF") (bl2:t "TBN_PREFOF") (bl2:t "TBN_KEEP"))
                 (bl2:first (list (bl2:aget bl2:opt 'tb_nmode) 0)))
  (bl2:fill-list "p_nmode"
                 (list (bl2:t "NM_PREF_NUM") (bl2:t "NM_ATTR_ONLY")
                       (bl2:t "NM_ATTR_NUM") (bl2:t "NM_BLK_NUM") (bl2:t "NM_CUSTOM")
                       (bl2:t "NM_TITLE_ONLY") (bl2:t "NM_TITLE_NUM") (bl2:t "NM_ATTR_CONT"))
                 (bl2:aget bl2:opt 'nmode))
  (bl2:fill-list "p_digits" '("1 (1)" "2 (01)" "3 (001)" "4 (0001)")
                 (1- (bl2:aget bl2:opt 'digits)))
  (bl2:fill-list "p_labpos"
                 (list (bl2:t "POS_NONE")
                       (bl2:t "POS_TC") (bl2:t "POS_TR") (bl2:t "POS_TL")
                       (bl2:t "POS_BC") (bl2:t "POS_BR") (bl2:t "POS_BL")
                       (bl2:t "POS_RC") (bl2:t "POS_LC"))
                 (bl2:idx (bl2:aget bl2:opt 'labpos) bl2:pos-keys))
  (bl2:fill-list "p_labsrc"
                 (list (bl2:t "LS_NAME") (bl2:t "LS_BLK_NAME")
                       (bl2:t "LS_ATTR") (bl2:t "LS_CUSTOM") (bl2:t "LS_TITLE"))
                 (bl2:aget bl2:opt 'labsrc)))

(defun bl2:draw-preview (geom lbltext / pw ph dx dy ww hh margin fitw fith s ox oy
                         map seg rect lht lw lbox lx1 ly1 lx2 ly2 lcy)
  (setq dx (vl-catch-all-apply 'dimx_tile (list "pv_img"))
        dy (vl-catch-all-apply 'dimy_tile (list "pv_img"))
        pw (if (and (numberp dx) (> dx 0)) dx 280)
        ph (if (and (numberp dy) (> dy 0)) dy 140))
  (start_image "pv_img")
  (fill_image 0 0 (1- pw) (1- ph) 0)
  (if geom
    (progn
      (setq ww (nth 0 geom) hh (nth 1 geom) margin (nth 2 geom)
            fitw (nth 4 geom) fith (nth 5 geom)
            s (* 0.88 (min (/ (* 1.0 pw) ww) (/ (* 1.0 ph) hh)))
            ox (/ (- pw (* ww s)) 2.0)
            oy (/ (- ph (* hh s)) 2.0))
      (setq map (function (lambda (x y)
                            (list (fix (+ ox (* x s)))
                                  (fix (- ph (+ oy (* y s))))))))
      (setq seg (function (lambda (x1 y1 x2 y2 col / p q)
                            (setq p (apply map (list x1 y1))
                                  q (apply map (list x2 y2)))
                            (vector_image (car p) (cadr p) (car q) (cadr q) col))))
      (setq rect (function (lambda (x1 y1 x2 y2 col)
                             (apply seg (list x1 y1 x2 y1 col))
                             (apply seg (list x2 y1 x2 y2 col))
                             (apply seg (list x2 y2 x1 y2 col))
                             (apply seg (list x1 y2 x1 y1 col)))))
      (apply rect (list 0.0 0.0 ww hh 7))
      (apply rect (list margin margin (- ww margin) (- hh margin) 8))
      (apply rect (list (- (/ ww 2.0) (/ fitw 2.0)) (- (/ hh 2.0) (/ fith 2.0))
                        (+ (/ ww 2.0) (/ fitw 2.0)) (+ (/ hh 2.0) (/ fith 2.0)) 2))
      (if bl2:tb-rel
        (apply rect
          (list (+ (- (/ ww 2.0) (/ fitw 2.0)) (* (nth 0 bl2:tb-rel) fitw))
                (+ (- (/ hh 2.0) (/ fith 2.0)) (* (nth 1 bl2:tb-rel) fith))
                (+ (- (/ ww 2.0) (/ fitw 2.0)) (* (nth 2 bl2:tb-rel) fitw))
                (+ (- (/ hh 2.0) (/ fith 2.0)) (* (nth 3 bl2:tb-rel) fith))
                3)))
      (if (and (bl2:aget bl2:opt 'label)
               lbltext (/= lbltext "")
               (/= (strcase (bl2:str (bl2:aget bl2:opt 'labpos))) "NONE"))
        (progn
          (setq lht (max (* 0.035 hh) (bl2:aget bl2:opt 'labelht))
                lw (min (* 0.45 ww) (max (* 2.5 lht) (* 0.65 lht (strlen lbltext))))
                lbox (bl2:label-box ww hh margin lw lht (bl2:aget bl2:opt 'labpos)))
          (if lbox
            (progn
              (setq lx1 (nth 0 lbox) ly1 (nth 1 lbox)
                    lx2 (nth 2 lbox) ly2 (nth 3 lbox)
                    lcy (/ (+ ly1 ly2) 2.0))
              (apply rect (list lx1 ly1 lx2 ly2 4))
              (apply seg (list lx1 lcy lx2 lcy 4))))))))
  (end_image))

(defun bl2:format-rows (items / n tags extra v bb out)
  (setq n 0 tags (bl2:tags items))
  (foreach itm items
    (setq n (1+ n) extra "" bb (bl2:aget itm 'bounds))
    (foreach tg tags
      (setq v (bl2:str (cdr (bl2:assoc-ci tg (bl2:aget itm 'attrs)))))
      (if (/= v "") (setq extra (strcat extra "  " tg "=" v))))
    (setq out (cons (strcat (bl2:pad n 3) "  " (bl2:str (bl2:aget itm 'name))
                            "  [" (rtos (cadr bb) 2 1) "x" (rtos (caddr bb) 2 1) "]"
                            extra)
                    out)))
  (reverse out))

(defun bl2:refresh-tb-ui (/ tbtags tdisp cur_t cur_n tidx nidx rx1 ry1 rx2 ry2 pctw pcth)
  (setq tbtags (mapcar 'car bl2:tb-attrs)
        tdisp (cons "-"
                    (mapcar '(lambda (p)
                               (if (= (bl2:trim (cdr p)) "")
                                 (car p)
                                 (strcat (car p) " [" (cdr p) "]")))
                            bl2:tb-attrs))
        cur_t (bl2:str (bl2:aget bl2:opt 'tb_tattr))
        cur_n (bl2:str (bl2:aget bl2:opt 'tb_nattr))
        tidx (if (and (/= cur_t "") (bl2:pos-ci cur_t tbtags)) (1+ (bl2:pos-ci cur_t tbtags)) 0)
        nidx (if (and (/= cur_n "") (bl2:pos-ci cur_n tbtags)) (1+ (bl2:pos-ci cur_n tbtags)) 0))
  (bl2:fill-list "p_tb_tattr" tdisp tidx)
  (bl2:fill-list "p_tb_nattr" tdisp nidx)
  (bl2:tile-set "e_tb_tpart" (bl2:str (bl2:aget bl2:opt 'tb_tpart)))
  (bl2:tile-set "e_tb_npref" (bl2:str (bl2:aget bl2:opt 'tb_npref)))
  (if (and bl2:tb-obj bl2:tb-rel)
    (progn
      (setq rx1 (nth 0 bl2:tb-rel) ry1 (nth 1 bl2:tb-rel)
            rx2 (nth 2 bl2:tb-rel) ry2 (nth 3 bl2:tb-rel)
            pctw (rtos (* 100.0 (- rx2 rx1)) 2 0)
            pcth (rtos (* 100.0 (- ry2 ry1)) 2 0))
      (bl2:tile-set "tx_tbinfo"
        (strcat (bl2:t "MSG_TBINFO") ": " (bl2:str bl2:tb-name)
                " | " (bl2:t "MSG_TBAREA") ": " pctw "%x" pcth "%"
                " | " (bl2:t "MSG_TBPLANS") ": " (itoa (length bl2:tb-plans)))))
    (bl2:tile-set "tx_tbinfo" (bl2:t "MSG_TBNO"))))

(defun bl2:load-block (blkname / found tags curtag tagidx tagstr bb)
  (setq bl2:opt (bl2:aset bl2:opt 'block (bl2:str blkname)))
  (if (bl2:tb-active-p)
    (setq bl2:base bl2:tb-plans
          bl2:bad 0)
    (if (= (bl2:trim blkname) "")
      (setq bl2:base nil bl2:bad 0)
      (setq found (bl2:collect blkname)
            bl2:base (car found)
            bl2:bad (cadr found))))
  (bl2:refresh-tb-ui)
  (setq tags (bl2:tags bl2:base)
        bl2:taglist tags
        curtag (bl2:aget bl2:opt 'attrtag))
  (if (and tags (or (= curtag "") (not (bl2:pos curtag tags))))
    (setq curtag (car tags)
          bl2:opt (bl2:aset bl2:opt 'attrtag curtag)))
  (if (and tags (not (bl2:tb-active-p)) (= (bl2:aget bl2:opt 'nmode) 0))
    (progn
      (setq bl2:opt (bl2:aset bl2:opt 'nmode 7))
      (bl2:tile-set "p_nmode" "7")))
  (setq tagidx (if tags (bl2:idx curtag tags) 0)
        tagstr (if tags (apply 'strcat (mapcar '(lambda (x) (strcat x " ")) tags))
                        (bl2:t "MSG_NONE"))
        bb (if bl2:base (bl2:aget (car bl2:base) 'bounds) nil))
  (bl2:fill-list "p_attr" (if tags tags (list (bl2:t "MSG_NONE"))) tagidx)
  (bl2:tile-set "tx_blkinfo"
    (if bb
      (strcat (bl2:t "MSG_FOUND") ": " (itoa (length bl2:base))
              " | " (bl2:t "MSG_BAD") ": " (itoa bl2:bad)
              " | W=" (rtos (cadr bb) 2 1) " H=" (rtos (caddr bb) 2 1)
              " | " (bl2:t "MSG_TAGS") ": " tagstr)
      (bl2:t "MSG_NOBLK")))
  (setq bl2:sel 0)
  (bl2:sync-patterns)
  (bl2:refresh-ui 0))

(defun bl2:sync-patterns (/ pat lpat)
  (if (/= (bl2:aget bl2:opt 'nmode) 4)
    (progn
      (setq pat (bl2:build-pattern bl2:opt)
            bl2:opt (bl2:aset bl2:opt 'pattern pat))
      (bl2:tile-set "e_pat" pat)))
  (if (/= (bl2:aget bl2:opt 'labsrc) 3)
    (progn
      (setq lpat (bl2:build-label-pattern bl2:opt)
            bl2:opt (bl2:aset bl2:opt 'labelptn lpat))
      (bl2:tile-set "e_labtxt" lpat))))

(defun bl2:update-p1-modes (/ lblon nmode tmode nmode_tb)
  (setq lblon (and (bl2:aget bl2:opt 'label)
                   (/= (strcase (bl2:str (bl2:aget bl2:opt 'labpos))) "NONE"))
        nmode (bl2:first (list (bl2:aget bl2:opt 'nmode) 0)))
  (bl2:tile-mode "p_labsrc" (if lblon 0 1))
  (bl2:tile-mode "e_labtxt" (if lblon 0 1))
  (bl2:tile-mode "e_labht"  (if lblon 0 1))
  (bl2:tile-mode "p_style"  (if lblon 0 1))
  (bl2:tile-mode "p_attr"   (if (member nmode '(1 2 7)) 0 1))
  (if (= (bl2:aget bl2:opt 'tb_mode) 1)
    (progn
      (setq tmode (bl2:first (list (bl2:aget bl2:opt 'tb_tmode) 1))
            nmode_tb (bl2:first (list (bl2:aget bl2:opt 'tb_nmode) 0)))
      (bl2:tile-mode "e_tb_tpart" (if (= tmode 0) 1 0))
      (bl2:tile-mode "e_tb_npref" (if (member nmode_tb '(1 3)) 0 1)))))

(defun bl2:refresh-ui (sel / itm geom seq lpat lseed poscode lblpv posname)
  (bl2:update-p1-modes)
  (setq bl2:base (bl2:order bl2:base (bl2:aget bl2:opt 'rtl))
        bl2:items (bl2:name-all bl2:base (bl2:aget bl2:opt 'pattern)
                                bl2:overrides bl2:existing
                                (bl2:aget bl2:opt 'startnum)
                                (bl2:aget bl2:opt 'digits)))
  (if (or (< sel 0) (>= sel (length bl2:items))) (setq sel 0))
  (setq bl2:sel sel)
  (bl2:fill-list "l_items" (bl2:format-rows bl2:items) sel)
  (setq itm (if bl2:items (nth sel bl2:items) nil)
        geom (if itm (bl2:geom bl2:opt itm bl2:mmu) nil)
        seq (if itm (bl2:first (list (bl2:aget itm 'seq) 1)) 1)
        lpat (bl2:aget bl2:opt 'labelptn)
        lseed (bl2:seed (bl2:parse lpat) (bl2:aget bl2:opt 'startnum) (bl2:aget bl2:opt 'digits))
        poscode (strcase (bl2:str (bl2:aget bl2:opt 'labpos)))
        lblpv (if (and itm (bl2:aget bl2:opt 'label) (/= poscode "NONE"))
                (bl2:pat-eval lpat itm seq (cadr lseed))
                "")
        posname (bl2:t (strcat "POS_" poscode)))
  (bl2:tile-set "e_custom" (if itm (bl2:str (bl2:aget itm 'name)) ""))
  (bl2:draw-preview geom lblpv)
  (bl2:tile-set "tx_info"
    (cond
      ((null itm) (bl2:t "MSG_NOBLK"))
      ((null geom) (bl2:t "MSG_MRGBIG"))
      (T (strcat (bl2:str (bl2:aget itm 'name))
                 " | " (rtos (nth 0 geom) 2 0) "x" (rtos (nth 1 geom) 2 0)
                 " | " (bl2:t "MSG_SCALE") " 1:" (rtos (bl2:scale-denom (nth 3 geom)) 2 1)
                 (if (/= lblpv "")
                   (strcat " | [" posname ": " lblpv "]")
                   ""))))))

(defun bl2:harvest-tiles (/ m h st)
  (setq m (atof (bl2:tile-get "e_margin"))
        h (atof (bl2:tile-get "e_labht"))
        st (atoi (bl2:tile-get "e_start")))
  (if (< m 0.0) (setq m 5.0))
  (if (<= h 0.0) (setq h 3.5))
  (if (< st 1) (setq st 1))
  (setq bl2:opt (bl2:aset bl2:opt 'margin m)
        bl2:opt (bl2:aset bl2:opt 'labelht h)
        bl2:opt (bl2:aset bl2:opt 'prefix (bl2:tile-get "e_prefix"))
        bl2:opt (bl2:aset bl2:opt 'startnum st)
        bl2:opt (bl2:aset bl2:opt 'pattern (bl2:tile-get "e_pat"))
        bl2:opt (bl2:aset bl2:opt 'labelptn (bl2:tile-get "e_labtxt"))
        bl2:opt (if (= (bl2:aget bl2:opt 'tb_mode) 1)
                  (bl2:aset (bl2:aset bl2:opt 'tb_tpart (bl2:tile-get "e_tb_tpart"))
                            'tb_npref (bl2:tile-get "e_tb_npref"))
                  bl2:opt))
  (bl2:sync-patterns)
  (bl2:refresh-ui bl2:sel))

(defun bl2:on-toggle-label (val)
  (if (= val "1")
    (progn
      (setq bl2:opt (bl2:aset bl2:opt 'label T))
      (if (= (strcase (bl2:str (bl2:aget bl2:opt 'labpos))) "NONE")
        (progn
          (setq bl2:opt (bl2:aset bl2:opt 'labpos "TC"))
          (bl2:tile-set "p_labpos" "1"))))
    (progn
      (setq bl2:opt (bl2:aset bl2:opt 'label nil)
            bl2:opt (bl2:aset bl2:opt 'labpos "NONE"))
      (bl2:tile-set "p_labpos" "0")))
  (bl2:refresh-ui bl2:sel))

(defun bl2:on-change-labpos (idx / code)
  (setq code (nth idx bl2:pos-keys)
        bl2:opt (bl2:aset bl2:opt 'labpos code))
  (if (= code "NONE")
    (progn
      (setq bl2:opt (bl2:aset bl2:opt 'label nil))
      (bl2:tile-set "t_label" "0"))
    (progn
      (setq bl2:opt (bl2:aset bl2:opt 'label T))
      (bl2:tile-set "t_label" "1")))
  (bl2:refresh-ui bl2:sel))

(defun bl2:switch-lang ()
  (bl2:harvest-tiles)
  (setq bl2:opt (bl2:aset bl2:opt 'lang
                  (if (= (bl2:aget bl2:opt 'lang) "AR") "EN" "AR")))
  (done_dialog 9))

(defun bl2:apply-custom (val / itm hdl)
  (setq itm (if bl2:items (nth bl2:sel bl2:items) nil))
  (if itm
    (progn
      (setq hdl (bl2:str (bl2:aget itm 'handle))
            bl2:overrides (bl2:aset bl2:overrides hdl (bl2:trim val)))
      (bl2:refresh-ui bl2:sel))))

(defun bl2:check-active (doc / lay ps vps o ed sc vpl msg cs)
  (setq lay (vla-get-ActiveLayout doc)
        ps (bl2:paper-size lay)
        vps 0
        sc "-"
        vpl "-")
  (vlax-for o (vla-get-Block lay)
    (if (= (vla-get-ObjectName o) "AcDbViewport")
      (progn
        (setq ed (entget (vlax-vla-object->ename o)))
        (if (/= (cdr (assoc 69 ed)) 1)
          (progn
            (setq cs (bl2:get o 'CustomScale)
                  vps (1+ vps)
                  vpl (bl2:str (bl2:get o 'Layer)))
            ;; FIX: CustomScale can be nil / zero
            (setq sc (if (and (numberp cs) (> cs 0.0))
                       (strcat "1:" (rtos (bl2:scale-denom (/ cs bl2:mmu)) 2 2))
                       "-")))))))
  (setq msg (strcat "BL2LA v" bl2:ver " - " (bl2:str (getvar "CTAB")) "\n"
                    (bl2:t "LBL_DEV") " " (bl2:str (bl2:get lay 'ConfigName)) "\n"
                    (bl2:t "LBL_SHEET") " "
                    (if ps (strcat (rtos (car ps) 2 1) " x " (rtos (cadr ps) 2 1) " mm") "-") "\n"
                    (bl2:t "MSG_VP") ": " (itoa vps) " (Layer: " vpl ")  |  " (bl2:t "MSG_SCALE") ": " sc "\n"
                    (bl2:t "TGL_LW") ": " (if (= (bl2:get lay 'PlotWithLineweights) :vlax-true) "ON" "OFF")
                    "  |  " (bl2:t "TGL_TR") ": "
                    (cond ((equal (bl2:trans-read lay) 1) "ON")
                          ((equal (bl2:trans-read lay) 0) "OFF")
                          (T "-"))))
  (alert msg))

;;; Interactive Step 1: Pick Master Title Block (الكليشة) + Empty Area (المنطقة الفارغة)
(defun bl2:pick-tb-empty-area-only (/ oldtile tbmin tbw tbh p1 p2 w1 w2 ex1 ey1 ex2 ey2 rx1 ry1 rx2 ry2)
  (if (null bl2:tb-obj)
    (bl2:pick-tb-and-area)
    (progn
      (setq oldtile (bl2:getvar "TILEMODE"))
      (if (= oldtile 0) (bl2:setvar "TILEMODE" 1))
      (setq bl2:tb-bounds (bl2:bounds bl2:tb-obj))
      (if bl2:tb-bounds
        (progn
          (setq tbmin (nth 3 bl2:tb-bounds)
                tbw (max 1e-4 (cadr bl2:tb-bounds))
                tbh (max 1e-4 (caddr bl2:tb-bounds))
                p1 (vl-catch-all-apply 'getpoint (list (strcat "\n" (bl2:t "MSG_PICKAREA1") ": "))))
          (if (and p1 (not (vl-catch-all-error-p p1)))
            (progn
              (setq p2 (vl-catch-all-apply 'getcorner (list p1 (strcat "\n" (bl2:t "MSG_PICKAREA2") ": "))))
              (if (and p2 (not (vl-catch-all-error-p p2)))
                (progn
                  (setq w1 (trans p1 1 0)
                        w2 (trans p2 1 0)
                        ex1 (min (car w1) (car w2))
                        ey1 (min (cadr w1) (cadr w2))
                        ex2 (max (car w1) (car w2))
                        ey2 (max (cadr w1) (cadr w2))
                        rx1 (max 0.0 (min 1.0 (/ (- ex1 (car tbmin)) tbw)))
                        ry1 (max 0.0 (min 1.0 (/ (- ey1 (cadr tbmin)) tbh)))
                        rx2 (max (+ rx1 0.01) (min 1.0 (/ (- ex2 (car tbmin)) tbw)))
                        ry2 (max (+ ry1 0.01) (min 1.0 (/ (- ey2 (cadr tbmin)) tbh)))
                        bl2:tb-rel (list rx1 ry1 rx2 ry2))))))))
      (if (numberp oldtile) (bl2:setvar "TILEMODE" oldtile)))))

(defun bl2:pick-tb-and-area (/ oldtile sel en obj b tbmin tbmax tbw tbh p1 p2 w1 w2
                             ex1 ey1 ex2 ey2 rx1 ry1 rx2 ry2 attrs tags)
  (setq oldtile (bl2:getvar "TILEMODE"))
  (if (= oldtile 0) (bl2:setvar "TILEMODE" 1))
  (setq sel (vl-catch-all-apply 'entsel (list (strcat "\n" (bl2:t "MSG_PICKTB") ": "))))
  (if (and sel (not (vl-catch-all-error-p sel)))
    (progn
      (setq en (car sel))
      (if (/= (cdr (assoc 0 (entget en))) "INSERT")
        (alert (bl2:t "MSG_NOTINS"))
        (progn
          (setq obj (vlax-ename->vla-object en)
                b (bl2:bounds obj))
          (if b
            (progn
              (setq tbmin (nth 3 b)
                    tbmax (nth 4 b)
                    tbw (max 1e-4 (cadr b))
                    tbh (max 1e-4 (caddr b))
                    p1 (vl-catch-all-apply 'getpoint (list (strcat "\n" (bl2:t "MSG_PICKAREA1") ": "))))
              (if (and p1 (not (vl-catch-all-error-p p1)))
                (progn
                  (setq p2 (vl-catch-all-apply 'getcorner (list p1 (strcat "\n" (bl2:t "MSG_PICKAREA2") ": "))))
                  (if (and p2 (not (vl-catch-all-error-p p2)))
                    (progn
                      (setq w1 (trans p1 1 0)
                            w2 (trans p2 1 0)
                            ex1 (min (car w1) (car w2))
                            ey1 (min (cadr w1) (cadr w2))
                            ex2 (max (car w1) (car w2))
                            ey2 (max (cadr w1) (cadr w2))
                            rx1 (max 0.0 (min 1.0 (/ (- ex1 (car tbmin)) tbw)))
                            ry1 (max 0.0 (min 1.0 (/ (- ey1 (cadr tbmin)) tbh)))
                            rx2 (max (+ rx1 0.01) (min 1.0 (/ (- ex2 (car tbmin)) tbw)))
                            ry2 (max (+ ry1 0.01) (min 1.0 (/ (- ey2 (cadr tbmin)) tbh)))
                            attrs (bl2:attrs obj)
                            tags (mapcar 'car attrs)
                            bl2:tb-obj obj
                            bl2:tb-name (bl2:effname obj)
                            bl2:tb-bounds b
                            bl2:tb-rel (list rx1 ry1 rx2 ry2)
                            bl2:tb-attrs attrs)
                      ;; Auto-select default Title & Numbering attributes if not already chosen
                      (if (and tags (or (= (bl2:aget bl2:opt 'tb_tattr) "")
                                        (not (bl2:pos-ci (bl2:aget bl2:opt 'tb_tattr) tags))))
                        (setq bl2:opt (bl2:aset bl2:opt 'tb_tattr (car tags))))
                      (if (and (> (length tags) 1)
                               (or (= (bl2:aget bl2:opt 'tb_nattr) "")
                                   (not (bl2:pos-ci (bl2:aget bl2:opt 'tb_nattr) tags))))
                        (setq bl2:opt (bl2:aset (bl2:aset bl2:opt 'tb_nattr (cadr tags)) 'tb_nmode 0)))))))))))))
  (if (numberp oldtile) (bl2:setvar "TILEMODE" oldtile)))

;;; Interactive Step 2: Window-select the bottom row of plans WITH their upper title texts
(defun bl2:pick-tb-plans-window (/ oldtile ss plans)
  (setq oldtile (bl2:getvar "TILEMODE"))
  (if (= oldtile 0) (bl2:setvar "TILEMODE" 1))
  (if (null bl2:tb-obj)
    (bl2:pick-tb-and-area))
  (if bl2:tb-obj
    (progn
      (princ (strcat "\n" (bl2:t "MSG_SELPLANS") "..."))
      (setq ss (vl-catch-all-apply 'ssget nil))
      (if (and ss (not (vl-catch-all-error-p ss)))
        (progn
          (setq plans (bl2:detect-plans-from-ss ss))
          (if plans
            (progn
              (setq bl2:tb-plans plans
                    bl2:overrides nil
                    ;; Switch naming mode to "6. Text Above Plan ({title})" automatically
                    bl2:opt (bl2:aset bl2:opt 'nmode 5)
                    bl2:opt (bl2:aset bl2:opt 'pattern "{title}")))
            (alert (bl2:t "MSG_NOBLK")))))))
  (if (numberp oldtile) (bl2:setvar "TILEMODE" oldtile)))

;;; Interactive Step 2B: Add a single plan + title text manually
(defun bl2:pick-tb-plan-manual (/ oldtile p1 p2 w1 w2 px1 py1 px2 py2 b sel en obj tstr idx itm)
  (setq oldtile (bl2:getvar "TILEMODE"))
  (if (= oldtile 0) (bl2:setvar "TILEMODE" 1))
  (if (null bl2:tb-obj)
    (bl2:pick-tb-and-area))
  (if bl2:tb-obj
    (progn
      (setq p1 (vl-catch-all-apply 'getpoint (list (strcat "\n" (bl2:t "MSG_PICKP1") ": "))))
      (if (and p1 (not (vl-catch-all-error-p p1)))
        (progn
          (setq p2 (vl-catch-all-apply 'getcorner (list p1 (strcat "\n" (bl2:t "MSG_PICKP2") ": "))))
          (if (and p2 (not (vl-catch-all-error-p p2)))
            (progn
              (setq w1 (trans p1 1 0) w2 (trans p2 1 0)
                    px1 (min (car w1) (car w2)) py1 (min (cadr w1) (cadr w2))
                    px2 (max (car w1) (car w2)) py2 (max (cadr w1) (cadr w2))
                    b (list (list (/ (+ px1 px2) 2.0) (/ (+ py1 py2) 2.0))
                            (- px2 px1) (- py2 py1)
                            (list px1 py1) (list px2 py2))
                    sel (vl-catch-all-apply 'entsel (list (strcat "\n" (bl2:t "MSG_PICKTXT") ": ")))
                    tstr "")
              (if (and sel (not (vl-catch-all-error-p sel)) (car sel))
                (setq en (car sel)
                      obj (vl-catch-all-apply 'vlax-ename->vla-object (list en))
                      tstr (if (and obj (not (vl-catch-all-error-p obj)))
                             (bl2:entity-text en obj) "")))
              (if (= tstr "")
                (setq tstr (bl2:trim (getstring T (strcat "\n" (bl2:t "MSG_TYPETXT"))))))
              (if (= tstr "")
                (setq tstr (strcat "Plan-" (itoa (1+ (length bl2:tb-plans))))))
              (setq idx (1+ (length bl2:tb-plans))
                    itm (list (cons 'obj bl2:tb-obj)
                              (cons 'handle (strcat "PLAN_" (bl2:pad idx 3)))
                              (cons 'bounds b)
                              (cons 'twist 0.0)
                              (cons 'plan_title tstr)
                              (cons 'attrs (append (list (cons "TITLE" tstr)) bl2:tb-attrs))
                              (cons 'block (bl2:str bl2:tb-name))
                              (cons 'name tstr)
                              (cons 'seq idx))
                    bl2:tb-plans (append bl2:tb-plans (list itm))
                    bl2:opt (bl2:aset bl2:opt 'nmode 5)
                    bl2:opt (bl2:aset bl2:opt 'pattern "{title}"))))))))
  (if (numberp oldtile) (bl2:setvar "TILEMODE" oldtile)))

(defun bl2:pick-block-onscreen (/ oldtile sel en obj nm)
  (setq oldtile (bl2:getvar "TILEMODE"))
  (if (= oldtile 0) (bl2:setvar "TILEMODE" 1))
  (setq sel (vl-catch-all-apply 'entsel (list (strcat "\n" (bl2:t "MSG_PICK") ": "))))
  (if (and sel (not (vl-catch-all-error-p sel)))
    (progn
      (setq en (car sel))
      (if (= (cdr (assoc 0 (entget en))) "INSERT")
        (progn
          (setq obj (vlax-ename->vla-object en)
                nm (bl2:effname obj))
          (if (not (bl2:pos nm bl2:blklist))
            (setq bl2:blklist (cons nm bl2:blklist)))
          (setq bl2:opt (bl2:aset bl2:opt 'block nm)
                bl2:overrides nil))
        (alert (bl2:t "MSG_NOTINS")))))
  (if (numberp oldtile) (bl2:setvar "TILEMODE" oldtile)))

(defun bl2:pick-layer-onscreen (/ oldtile sel en ed typ lnm)
  (setq oldtile (bl2:getvar "TILEMODE"))
  (if (= oldtile 0) (bl2:setvar "TILEMODE" 1))
  (setq sel (vl-catch-all-apply 'entsel (list (strcat "\n" (bl2:t "MSG_PICKLAY") ": "))))
  (if (and sel (not (vl-catch-all-error-p sel)))
    (progn
      (setq en (car sel)
            ed (entget en)
            typ (strcase (bl2:str (cdr (assoc 0 ed))))
            lnm (bl2:str (cdr (assoc 8 ed))))
      (if (member typ '("LWPOLYLINE" "POLYLINE"))
        (if (/= lnm "")
          (progn
            (if (not (bl2:pos lnm bl2:laylist))
              (setq bl2:laylist (cons lnm bl2:laylist)))
            (setq bl2:opt (bl2:aset bl2:opt 'mp_layer lnm)
                  bl2:opt (bl2:aset bl2:opt 'mp_method 1))))
        (alert (bl2:t "MSG_NOTRECT")))))
  (if (numberp oldtile) (bl2:setvar "TILEMODE" oldtile)))

(defun bl2:setup-dialog (/ curblk blkidx devidx styidx ctbidx curctb)
  (setq curblk (bl2:aget bl2:opt 'block))
  (if (and bl2:blklist (or (= curblk "") (not (bl2:pos curblk bl2:blklist))))
    (setq curblk (car bl2:blklist)
          bl2:opt (bl2:aset bl2:opt 'block curblk)))
  (setq curctb (bl2:str (bl2:aget bl2:opt 'ctb))
        blkidx (bl2:idx curblk bl2:blklist)
        devidx (bl2:idx (bl2:aget bl2:opt 'device) bl2:devlist)
        styidx (bl2:idx (bl2:aget bl2:opt 'style) bl2:stylist)
        ctbidx (if (and (/= curctb "") (bl2:pos-ci curctb (bl2:ctb-value-list)))
                 (1+ (bl2:pos-ci curctb (bl2:ctb-value-list)))
                 0))
  (bl2:apply-labels)
  (bl2:fill-list "p_block" (if bl2:blklist bl2:blklist (list (bl2:t "MSG_NONE"))) blkidx)
  (bl2:fill-list "p_sheet" '("A0" "A1" "A2" "A3" "A4")
                 (bl2:idx (bl2:aget bl2:opt 'sheet) '("A0" "A1" "A2" "A3" "A4")))
  (bl2:fill-list "p_dev" bl2:devlist devidx)
  (bl2:fill-list "p_ctb" (cons "-" (bl2:ctb-display-list)) ctbidx)
  (bl2:fill-list "p_style" bl2:stylist styidx)
  (bl2:tile-set "e_margin" (rtos (bl2:aget bl2:opt 'margin) 2 2))
  (bl2:tile-set "t_lw" (if (bl2:aget bl2:opt 'lw) "1" "0"))
  (bl2:tile-set "t_trans" (if (bl2:aget bl2:opt 'trans) "1" "0"))
  (bl2:tile-set "t_one" (if (bl2:aget bl2:opt 'one) "1" "0"))
  (bl2:tile-set "t_automgr" (if (bl2:aget bl2:opt 'automgr) "1" "0"))
  (bl2:tile-set "r_frm_many" (if (= (bl2:aget bl2:opt 'tb_mode) 1) "0" "1"))
  (bl2:tile-set "r_frm_once" (if (= (bl2:aget bl2:opt 'tb_mode) 1) "1" "0"))
  (bl2:tile-set "r_rtl" (if (bl2:aget bl2:opt 'rtl) "1" "0"))
  (bl2:tile-set "r_ltr" (if (bl2:aget bl2:opt 'rtl) "0" "1"))
  (bl2:tile-set "e_prefix" (bl2:aget bl2:opt 'prefix))
  (bl2:tile-set "e_start" (itoa (bl2:aget bl2:opt 'startnum)))
  (bl2:tile-set "e_pat" (bl2:aget bl2:opt 'pattern))
  (bl2:tile-set "t_label" (if (bl2:aget bl2:opt 'label) "1" "0"))
  (bl2:tile-set "e_labtxt" (bl2:aget bl2:opt 'labelptn))
  (bl2:tile-set "e_labht" (rtos (bl2:aget bl2:opt 'labelht) 2 2))
  (bl2:load-block curblk)
  ;; Tile Actions
  (action_tile "r_frm_many"
    "(if (= (bl2:aget bl2:opt 'tb_mode) 1) (progn (bl2:harvest-tiles) (setq bl2:opt (bl2:aset bl2:opt 'tb_mode 0)) (done_dialog 9)))")
  (action_tile "r_frm_once"
    "(if (/= (bl2:aget bl2:opt 'tb_mode) 1) (progn (bl2:harvest-tiles) (setq bl2:opt (bl2:aset bl2:opt 'tb_mode 1)) (done_dialog 9)))")
  (action_tile "p_block"
    "(if bl2:blklist (progn (setq bl2:tb-plans nil bl2:overrides nil) (bl2:load-block (nth (atoi $value) bl2:blklist))))")
  (action_tile "b_pick"
    "(setq bl2:tb-plans nil) (bl2:harvest-tiles) (done_dialog 3)")
  (action_tile "b_tb_pick"
    "(bl2:harvest-tiles) (done_dialog 14)")
  (action_tile "b_tb_plans"
    "(bl2:harvest-tiles) (done_dialog 15)")
  (action_tile "b_tb_add1"
    "(bl2:harvest-tiles) (done_dialog 16)")
  (action_tile "b_tb_clear"
    "(setq bl2:tb-obj nil bl2:tb-bounds nil bl2:tb-rel nil bl2:tb-plans nil bl2:overrides nil) (bl2:load-block (bl2:aget bl2:opt 'block))")
  (action_tile "p_tb_place"
    "(setq bl2:opt (bl2:aset bl2:opt 'tb_place (atoi $value))) (bl2:refresh-ui bl2:sel)")
  (action_tile "p_tb_tattr"
    "(setq bl2:opt (bl2:aset bl2:opt 'tb_tattr (if (= (atoi $value) 0) \"\" (car (nth (1- (atoi $value)) bl2:tb-attrs)))))")
  (action_tile "p_tb_tmode"
    "(setq bl2:opt (bl2:aset bl2:opt 'tb_tmode (atoi $value))) (bl2:update-p1-modes)")
  (action_tile "e_tb_tpart"
    "(setq bl2:opt (bl2:aset bl2:opt 'tb_tpart $value))")
  (action_tile "p_tb_nattr"
    "(setq bl2:opt (bl2:aset bl2:opt 'tb_nattr (if (= (atoi $value) 0) \"\" (car (nth (1- (atoi $value)) bl2:tb-attrs)))))")
  (action_tile "p_tb_nmode"
    "(setq bl2:opt (bl2:aset bl2:opt 'tb_nmode (atoi $value))) (bl2:update-p1-modes)")
  (action_tile "e_tb_npref"
    "(setq bl2:opt (bl2:aset bl2:opt 'tb_npref $value))")
  (action_tile "p_sheet"
    "(setq bl2:opt (bl2:aset bl2:opt 'sheet (nth (atoi $value) '(\"A0\" \"A1\" \"A2\" \"A3\" \"A4\")))) (bl2:harvest-tiles)")
  (action_tile "p_orient"
    "(setq bl2:opt (bl2:aset bl2:opt 'orient (nth (atoi $value) '(\"Auto\" \"Landscape\" \"Portrait\")))) (bl2:harvest-tiles)")
  (action_tile "p_dev"
    "(if bl2:devlist (setq bl2:opt (bl2:aset bl2:opt 'device (nth (atoi $value) bl2:devlist))))")
  (action_tile "b_tb_area"
    "(bl2:harvest-tiles) (done_dialog 17)")
  (action_tile "p_tb_tpos"
    "(setq bl2:opt (bl2:aset bl2:opt 'tb_tpos (atoi $value)))")
  (action_tile "p_ctb"
    "(setq bl2:opt (bl2:aset bl2:opt 'ctb (if (= (atoi $value) 0) \"\" (nth (1- (atoi $value)) (bl2:ctb-value-list)))))")
  (action_tile "b_ctb_edit"
    "(bl2:edit-ctb (bl2:aget bl2:opt 'ctb))")
  (action_tile "e_margin"
    "(bl2:harvest-tiles)")
  (action_tile "t_lw"
    "(setq bl2:opt (bl2:aset bl2:opt 'lw (= $value \"1\")))")
  (action_tile "t_trans"
    "(setq bl2:opt (bl2:aset bl2:opt 'trans (= $value \"1\")))")
  (action_tile "t_one"
    "(setq bl2:opt (bl2:aset bl2:opt 'one (= $value \"1\")))")
  (action_tile "t_automgr"
    "(setq bl2:opt (bl2:aset bl2:opt 'automgr (= $value \"1\")))")
  (action_tile "r_rtl"
    "(setq bl2:opt (bl2:aset bl2:opt 'rtl T)) (bl2:harvest-tiles)")
  (action_tile "r_ltr"
    "(setq bl2:opt (bl2:aset bl2:opt 'rtl nil)) (bl2:harvest-tiles)")
  (action_tile "p_nmode"
    "(setq bl2:opt (bl2:aset bl2:opt 'nmode (atoi $value))) (bl2:harvest-tiles)")
  (action_tile "e_prefix"
    "(bl2:harvest-tiles)")
  (action_tile "e_start"
    "(bl2:harvest-tiles)")
  (action_tile "p_digits"
    "(setq bl2:opt (bl2:aset bl2:opt 'digits (1+ (atoi $value)))) (bl2:harvest-tiles)")
  (action_tile "p_attr"
    "(if bl2:taglist (setq bl2:opt (bl2:aset bl2:opt 'attrtag (nth (atoi $value) bl2:taglist)))) (bl2:harvest-tiles)")
  (action_tile "e_pat"
    "(setq bl2:opt (bl2:aset bl2:opt 'nmode 4) bl2:opt (bl2:aset bl2:opt 'pattern $value)) (bl2:tile-set \"p_nmode\" \"4\") (bl2:refresh-ui bl2:sel)")
  (action_tile "t_label"
    "(bl2:on-toggle-label $value)")
  (action_tile "p_labpos"
    "(bl2:on-change-labpos (atoi $value))")
  (action_tile "p_labsrc"
    "(setq bl2:opt (bl2:aset bl2:opt 'labsrc (atoi $value))) (bl2:harvest-tiles)")
  (action_tile "e_labtxt"
    "(setq bl2:opt (bl2:aset bl2:opt 'labsrc 3) bl2:opt (bl2:aset bl2:opt 'labelptn $value)) (bl2:tile-set \"p_labsrc\" \"3\") (bl2:refresh-ui bl2:sel)")
  (action_tile "e_labht"
    "(bl2:harvest-tiles)")
  (action_tile "p_style"
    "(if bl2:stylist (setq bl2:opt (bl2:aset bl2:opt 'style (nth (atoi $value) bl2:stylist))))")
  (action_tile "l_items"
    "(bl2:refresh-ui (atoi $value))")
  (action_tile "e_custom"
    "(if (= $reason 1) (bl2:apply-custom $value))")
  (action_tile "b_apply"
    "(bl2:apply-custom (bl2:tile-get \"e_custom\"))")
  (action_tile "b_clear"
    "(bl2:apply-custom \"\")")
  (action_tile "b_reset"
    "(setq bl2:overrides nil) (bl2:refresh-ui bl2:sel)")
  (action_tile "b_help"
    "(bl2:open-help)")
  (action_tile "b_lang"
    "(bl2:switch-lang)")
  (action_tile "b_check"
    "(bl2:check-active (cadr (bl2:acad-doc)))")
  (action_tile "b_mgr"
    "(bl2:harvest-tiles) (done_dialog 2)")
  (action_tile "b_mplot"
    "(bl2:harvest-tiles) (done_dialog 7)")
  (action_tile "b_ok"
    "(bl2:harvest-tiles) (done_dialog 1)")
  (action_tile "b_cancel"
    "(done_dialog 0)"))

;;; ============================================================================
;;; 11. Page 2 Controller: Layout & Plot Manager Dialog (`bl2la_mgr`)
;;; ============================================================================

(defun bl2:mgr-apply-labels ()
  (bl2:tile-set "d_mgr"     (bl2:t "MGR_TITLE"))
  (bl2:tile-set "m_lbl_new" (bl2:t "MGR_LBL_NEW"))
  (bl2:tile-set "m_lbl_pat" (bl2:t "MGR_LBL_PAT"))
  (bl2:tile-set "m_lbl_dev" (bl2:t "LBL_DEV")))

(defun bl2:mgr-refresh (doc sel / lays n idxs rows firstidx cur dev)
  (setq lays (bl2:ordered-layouts doc)
        n (length lays)
        bl2:existing (bl2:existing-layouts doc)
        idxs (bl2:parse-sel sel n)
        bl2:msel idxs
        firstidx (if idxs (car idxs) 0)
        rows (bl2:mgr-format-rows lays)
        cur (if (and lays (>= firstidx 0) (< firstidx n)) (nth firstidx lays) nil)
        dev (if cur (bl2:str (bl2:get cur 'ConfigName)) (bl2:aget bl2:opt 'device)))
  (bl2:fill-list-multi "l_mlays" rows idxs)
  (bl2:tile-set "m_tx_count"
    (strcat (bl2:t "MSG_TOTLAY") ": " (itoa n)
            "   |   " (bl2:t "MSG_SELCNT") ": " (itoa (length idxs))
            (if cur (strcat "   |   Active: " (vla-get-Name cur)) "")))
  (bl2:tile-set "e_mname" (if cur (vla-get-Name cur) ""))
  (if (and dev (/= dev "") (bl2:pos dev bl2:devlist))
    (progn
      (setq bl2:mdev dev)
      (bl2:tile-set "p_mdev" (itoa (bl2:idx dev bl2:devlist))))))

(defun bl2:mgr-switch-lang ()
  (setq bl2:opt (bl2:aset bl2:opt 'lang
                  (if (= (bl2:aget bl2:opt 'lang) "AR") "EN" "AR")))
  (done_dialog 9))

(defun bl2:setup-mgr-dialog (doc / devidx)
  (setq bl2:mdev (bl2:aget bl2:opt 'device)
        devidx (bl2:idx bl2:mdev bl2:devlist))
  (bl2:mgr-apply-labels)
  (bl2:fill-list "p_mdev" bl2:devlist devidx)
  (bl2:tile-set "e_mpat" (bl2:aget bl2:opt 'pattern))
  (if (null bl2:msel) (setq bl2:msel '(0)))
  (bl2:mgr-refresh doc bl2:msel)
  ;; Manager Tile Actions (Multi-Select aware)
  (action_tile "l_mlays"
    "(bl2:mgr-refresh (cadr (bl2:acad-doc)) $value) (if (= $reason 4) (progn (setvar \"TILEMODE\" 0) (bl2:setvar \"CTAB\" (bl2:tile-get \"e_mname\"))))")
  (action_tile "e_mname"
    "(if (= $reason 1) (progn (bl2:mgr-rename-one (cadr (bl2:acad-doc)) (bl2:tile-get \"l_mlays\") $value) (bl2:mgr-refresh (cadr (bl2:acad-doc)) bl2:msel)))")
  (action_tile "b_mup"
    "(bl2:mgr-refresh (cadr (bl2:acad-doc)) (bl2:mgr-move (cadr (bl2:acad-doc)) (bl2:tile-get \"l_mlays\") -1))")
  (action_tile "b_mdn"
    "(bl2:mgr-refresh (cadr (bl2:acad-doc)) (bl2:mgr-move (cadr (bl2:acad-doc)) (bl2:tile-get \"l_mlays\") 1))")
  (action_tile "b_msort"
    "(bl2:mgr-refresh (cadr (bl2:acad-doc)) (bl2:mgr-sort (cadr (bl2:acad-doc)) nil))")
  (action_tile "b_mrev"
    "(bl2:mgr-refresh (cadr (bl2:acad-doc)) (bl2:mgr-sort (cadr (bl2:acad-doc)) T))")
  (action_tile "b_mdel"
    "(bl2:mgr-refresh (cadr (bl2:acad-doc)) (bl2:mgr-delete (cadr (bl2:acad-doc)) (bl2:tile-get \"l_mlays\") nil))")
  (action_tile "b_mdelall"
    "(bl2:mgr-refresh (cadr (bl2:acad-doc)) (bl2:mgr-delete (cadr (bl2:acad-doc)) '(0) T))")
  (action_tile "b_mren"
    "(bl2:mgr-rename-one (cadr (bl2:acad-doc)) (bl2:tile-get \"l_mlays\") (bl2:tile-get \"e_mname\")) (bl2:mgr-refresh (cadr (bl2:acad-doc)) bl2:msel)")
  (action_tile "b_mrenall"
    "(bl2:mgr-rename-all (cadr (bl2:acad-doc)) (bl2:tile-get \"e_mpat\")) (bl2:mgr-refresh (cadr (bl2:acad-doc)) bl2:msel)")
  (action_tile "p_mdev"
    "(if bl2:devlist (setq bl2:mdev (nth (atoi $value) bl2:devlist)))")
  (action_tile "b_mdevone"
    "(bl2:mgr-update-plotter (cadr (bl2:acad-doc)) (bl2:tile-get \"l_mlays\") bl2:mdev nil) (bl2:mgr-refresh (cadr (bl2:acad-doc)) bl2:msel)")
  (action_tile "b_mdevall"
    "(bl2:mgr-update-plotter (cadr (bl2:acad-doc)) '(0) bl2:mdev T) (bl2:mgr-refresh (cadr (bl2:acad-doc)) bl2:msel)")
  (action_tile "b_mplotone"
    "(done_dialog 6)")
  (action_tile "b_mplotall"
    "(done_dialog 4)")
  (action_tile "b_mpdf"
    "(done_dialog 10)")
  (action_tile "b_mpublish"
    "(done_dialog 5)")
  (action_tile "b_m_opendir"
    "(bl2:open-output-dir (bl2:dwg-dir))")
  (action_tile "b_mhelp"
    "(bl2:open-help)")
  (action_tile "b_mlang"
    "(bl2:mgr-switch-lang)")
  (action_tile "b_mback"
    "(done_dialog 1)")
  (action_tile "b_m_to_mp"
    "(done_dialog 7)")
  (action_tile "b_mclose"
    "(done_dialog 0)"))

;;; ============================================================================
;;; 12. Page 3 Controller: Direct Model Plot Dialog (`bl2la_mplot` - Shortcut PP)
;;; ============================================================================

(defun bl2:mp-apply-labels ()
  (bl2:tile-set "d_mplot"        (bl2:t "MP_TITLE"))
  (bl2:tile-set "mp_lbl_dev"     (bl2:t "LBL_DEV"))
  (bl2:tile-set "mp_lbl_sht"     (bl2:t "LBL_SHEET"))
  (bl2:tile-set "mp_lbl_ctb"     (bl2:t "MP_LBL_CTB"))
  (bl2:tile-set "mp_lbl_name"    (bl2:t "MP_LBL_NAME"))
  (bl2:tile-set "mp_lbl_lay"     (bl2:t "MP_LBL_LAY"))
  (bl2:tile-set "mp_lbl_cop"     (bl2:t "MP_LBL_COP"))
  (bl2:tile-set "mp_lbl_ori"     (bl2:t "MP_LBL_ORI"))
  (bl2:tile-set "mp_lbl_all"     (bl2:t "MP_TGL_ALL"))
  (bl2:tile-set "mp_lbl_scsel"   (bl2:t "MP_LBL_SCSEL"))
  (bl2:tile-set "mp_lbl_sc1x"    (bl2:t "MP_LBL_SC1X"))
  (bl2:tile-set "mp_lbl_scuni"   (bl2:t "MP_LBL_SCUNI"))
  (bl2:tile-set "mp_lbl_openpdf" (bl2:t "MP_TGL_OPENPDF"))
  (bl2:tile-set "mp_lbl_fmode"   (bl2:t "MP_LBL_FMODE"))
  (bl2:tile-set "mp_lbl_save"    (bl2:t "MP_LBL_SAVE"))
  (bl2:tile-set "mp_lbl_fsht"    (bl2:t "MP_LBL_FSHT"))
  (bl2:tile-set "mp_lbl_fscl"    (bl2:t "MP_LBL_FSCL"))
  (bl2:tile-set "mp_lbl_funit"   (bl2:t "MP_LBL_FUNIT"))
  (bl2:tile-set "mp_lbl_fori"    (bl2:t "MP_LBL_FORI"))
  (bl2:tile-set "mp_lbl_finfo"   (bl2:t "MP_LBL_FINFO")))

(defun bl2:mp-update-frinfo (/ doc dims w h utag sz ori sname ftype infopos infolbl)
  (setq doc (cadr (bl2:acad-doc))
        dims (bl2:fr-dims doc bl2:opt)
        w (nth 0 dims)
        h (nth 1 dims)
        utag (nth 3 dims)
        sz (nth 4 dims)
        ori (nth 5 dims)
        sname (nth 6 dims)
        ftype (bl2:first (list (bl2:aget bl2:opt 'fr_type) 1))
        infopos (bl2:first (list (bl2:aget bl2:opt 'fr_info) "Right"))
        infolbl (cond ((= infopos "Right")  (bl2:t "INF_RIGHT"))
                      ((= infopos "Left")   (bl2:t "INF_LEFT"))
                      ((= infopos "Bottom") (bl2:t "INF_BOTTOM"))
                      (T (bl2:t "INF_NONE"))))
  (bl2:tile-set "mp_tx_frinfo"
    (strcat sz " (" (if (= ori "Portrait") (bl2:t "PORT") (bl2:t "LAND")) ") " sname " : "
            (rtos w 2 2) "x" (rtos h 2 2) " [" utag "] | "
            (if (= ftype 1) (bl2:t "MP_R_FBLK") (bl2:t "MP_R_FPOLY"))
            " | " infolbl " | am-fr")))

;;; Frame count is cached: the document is only re-scanned when the selection
;;; key (method | block | layer) changes, not on every click.
(defun bl2:mp-update-modes (/ mth fitp curblk curlay key)
  (setq mth (bl2:first (list (bl2:aget bl2:opt 'mp_method) 0))
        fitp (bl2:aget bl2:opt 'mp_fit)
        curblk (bl2:str (bl2:aget bl2:opt 'block))
        curlay (bl2:str (bl2:aget bl2:opt 'mp_layer))
        key (strcat (itoa mth) "|" curblk "|" curlay))
  (if (or (null bl2:mpkey) (/= key bl2:mpkey))
    (setq bl2:mpcnt (length (bl2:mp-collect-frames bl2:opt T))
          bl2:mpkey key))
  ;; Enable/disable Block vs Layer selectors based on Print Method
  (bl2:tile-mode "p_mp_blk"     (if (= mth 1) 1 0))
  (bl2:tile-mode "b_mp_pickblk" (if (= mth 1) 1 0))
  (bl2:tile-mode "p_mp_layer"   (if (= mth 0) 1 0))
  (bl2:tile-mode "b_mp_picklay" (if (= mth 0) 1 0))
  ;; Enable/disable Engineering Scale selectors
  (bl2:tile-mode "p_mp_scsel"   (if fitp 1 0))
  (bl2:tile-mode "e_mp_scval"   (if fitp 1 0))
  (bl2:tile-mode "p_mp_scunit"  (if fitp 1 0))
  (bl2:tile-set "mp_tx_found"
    (strcat (bl2:t "MSG_FOUND") ": " (itoa bl2:mpcnt)
            (cond
              ((= mth 0) (strcat " | " (bl2:t "LBL_BLOCK") " " curblk))
              ((= mth 1) (strcat " | " (bl2:t "MP_LBL_LAY") " " curlay))
              (T (strcat " | " curblk " + " curlay)))))
  (bl2:mp-update-frinfo))

(defun bl2:mp-harvest (/ doc cop scval scunit num den vlist)
  (setq doc (cadr (bl2:acad-doc))
        cop (atoi (bl2:tile-get "e_mp_copies"))
        scval (atof (bl2:tile-get "e_mp_scval"))
        scunit (nth (atoi (bl2:tile-get "p_mp_scunit")) '("Auto" "m" "cm" "mm" "inch"))
        vlist (bl2:ctb-value-list))
  (if (< cop 1) (setq cop 1))
  (if (<= scval 0.0) (setq scval 100.0))
  ;; Convert Engineering Scale (1 : scval in scunit) into Plot mm (num) = Drawing Units (den)
  (setq num (bl2:fr-unit-mmu doc scunit)
        den scval)
  (if bl2:devlist
    (setq bl2:opt (bl2:aset bl2:opt 'device (nth (atoi (bl2:tile-get "p_mp_dev")) bl2:devlist))))
  (setq bl2:opt (bl2:aset bl2:opt 'mp_sheet (nth (atoi (bl2:tile-get "p_mp_sheet")) '("A0" "A1" "A2" "A3" "A4"))))
  (if vlist
    (setq bl2:opt (bl2:aset bl2:opt 'mp_ctb (nth (atoi (bl2:tile-get "p_mp_ctb")) vlist))))
  (if bl2:blklist
    (setq bl2:opt (bl2:aset bl2:opt 'block (nth (atoi (bl2:tile-get "p_mp_blk")) bl2:blklist))))
  (if bl2:laylist
    (setq bl2:opt (bl2:aset bl2:opt 'mp_layer (nth (atoi (bl2:tile-get "p_mp_layer")) bl2:laylist))))
  (setq bl2:opt (bl2:aset bl2:opt 'mp_orient (nth (atoi (bl2:tile-get "p_mp_orient")) '("Auto" "Landscape" "Portrait")))
        bl2:opt (bl2:aset bl2:opt 'mp_copies cop)
        bl2:opt (bl2:aset bl2:opt 'mp_scsel (nth (atoi (bl2:tile-get "p_mp_scsel")) bl2:scale-names))
        bl2:opt (bl2:aset bl2:opt 'mp_scval scval)
        bl2:opt (bl2:aset bl2:opt 'mp_scunit scunit)
        bl2:opt (bl2:aset bl2:opt 'mp_num num)
        bl2:opt (bl2:aset bl2:opt 'mp_den den)
        bl2:opt (bl2:aset bl2:opt 'mp_dir (bl2:tile-get "e_mp_dir"))
        bl2:opt (bl2:aset bl2:opt 'fr_sheet (nth (atoi (bl2:tile-get "p_fr_sheet")) '("A0" "A1" "A2" "A3" "A4")))
        bl2:opt (bl2:aset bl2:opt 'fr_scale (nth (atoi (bl2:tile-get "p_fr_scale")) bl2:scale-names))
        bl2:opt (bl2:aset bl2:opt 'fr_unit (nth (atoi (bl2:tile-get "p_fr_unit")) '("Auto" "m" "cm" "mm" "inch")))
        bl2:opt (bl2:aset bl2:opt 'fr_orient (nth (atoi (bl2:tile-get "p_fr_orient")) '("Landscape" "Portrait")))
        bl2:opt (bl2:aset bl2:opt 'fr_info (nth (atoi (bl2:tile-get "p_fr_info")) '("Right" "Left" "Bottom" "None")))))

;;; Style-sheet folder (first entry of the PrinterStyleSheetDir preference)
(defun bl2:ps-dir (/ dirs)
  (setq dirs (bl2:ps-dirs))
  (if dirs (last dirs) nil))

;;; Open a file or folder in Windows Explorer / default associated app
(defun bl2:open-path (path / r sh)
  (setq path (bl2:trim (bl2:str path)))
  (if (/= path "")
    (progn
      (setq sh (vl-catch-all-apply 'vlax-create-object (list "Shell.Application")))
      (if (and sh (not (vl-catch-all-error-p sh)))
        (progn
          (setq r (vl-catch-all-apply 'vlax-invoke (list sh 'ShellExecute path "" "" "open" 1)))
          (vl-catch-all-apply 'vlax-release-object (list sh))))
      (if (or (null sh) (vl-catch-all-error-p sh) (vl-catch-all-error-p r))
        (vl-catch-all-apply 'startapp (list "explorer.exe" (strcat "\"" path "\""))))))
  T)

;;; Ensure output folder exists (or fall back to drawing folder) and open it in Explorer
(defun bl2:open-output-dir (dir / target)
  (setq target (bl2:trim (bl2:str dir)))
  (while (and (> (strlen target) 3) (member (substr target (strlen target) 1) '("\\" "/")))
    (setq target (substr target 1 (1- (strlen target)))))
  (if (= target "")
    (setq target (bl2:dwg-dir)))
  (if (not (vl-file-directory-p target))
    (vl-catch-all-apply 'vl-mkdir (list target)))
  (if (not (vl-file-directory-p target))
    (setq target (bl2:dwg-dir)))
  (bl2:open-path target))

;;; Open the selected Plot Style (.ctb) in AutoCAD's Plot Style Table Editor (styexe.exe)
(defun bl2:edit-ctb (ctbval / u fn full cands acadexe acaddir sty ok)
  (setq u (strcase (bl2:trim (bl2:str ctbval))))
  (if (= u "*NOPALE*")
    (setq full (bl2:ensure-nopale-ctb))
    (progn
      (setq fn (bl2:str (bl2:resolve-ctb-file ctbval)))
      (if (or (= (bl2:trim fn) "") (= (bl2:trim fn) "-") (= (strcase (bl2:trim fn)) "NONE"))
        (setq fn (bl2:first (append bl2:ctblist '("monochrome.ctb")))))
      (setq full (bl2:find-ctb-path fn))))
  ;; If still not found by name, fall back to the first existing .ctb file in Plot Styles
  (if (null full)
    (progn
      (setq cands (append bl2:ctblist '("monochrome.ctb" "acad.ctb")))
      (foreach c cands
        (if (null full)
          (setq full (bl2:find-ctb-path c))))))
  (if full
    (progn
      (setq acadexe (findfile "acad.exe")
            acaddir (if (and acadexe (= (type acadexe) 'STR)) (vl-filename-directory acadexe) nil)
            sty (bl2:first
                  (list (if acaddir (findfile (strcat acaddir "\\styexe.exe")) nil)
                        (findfile "styexe.exe")))
            ok (if sty
                 (vl-catch-all-apply 'startapp (list (bl2:str sty) (strcat "\"" (bl2:str full) "\"")))
                 nil))
      (if (or (vl-catch-all-error-p ok) (null ok))
        (bl2:open-path full)))
    (if (bl2:ps-dir)
      (bl2:open-path (bl2:ps-dir))))
  T)

;;; Open help & tools page in default browser
(defun bl2:open-help (/ url r sh)
  (setq url "https://alhlhli.github.io/lisps.html"
        r (vl-catch-all-apply 'startapp (list "explorer.exe" url)))
  (if (or (vl-catch-all-error-p r) (null r))
    (progn
      (setq sh (vl-catch-all-apply 'vlax-create-object (list "Shell.Application")))
      (if (and sh (not (vl-catch-all-error-p sh)))
        (progn
          (vl-catch-all-apply 'vlax-invoke (list sh 'ShellExecute url "" "" "open" 1))
          (vl-catch-all-apply 'vlax-release-object (list sh))))))
  T)

;;; The chosen CTB/STB is copied into the Plot Styles folder so that AutoCAD
;;; can resolve it by file name.
(defun bl2:mp-add-ctb (/ fn nam psd dest ok r)
  (setq fn (vl-catch-all-apply 'getfiled
             (list (bl2:t "MP_LBL_CTB") (bl2:str (bl2:getvar "ROAMABLEROOTPREFIX")) "ctb;stb" 0)))
  (if (and fn (not (vl-catch-all-error-p fn)) (= (type fn) 'STR) (/= fn ""))
    (progn
      (setq nam (strcat (vl-filename-base fn) (vl-filename-extension fn))
            psd (bl2:ps-dir)
            dest (if psd (strcat psd "\\" nam) nil)
            ok T)
      (if (and dest (not (findfile dest)))
        (progn
          (setq r (vl-catch-all-apply 'vl-file-copy (list fn dest)))
          (if (or (vl-catch-all-error-p r) (null r))
            (setq ok nil))))
      (if (not ok)
        (alert (bl2:t "MSG_CTBCOPY"))
        (progn
          (if (not (bl2:pos nam bl2:ctblist))
            (setq bl2:ctblist (cons nam bl2:ctblist)))
          (setq bl2:opt (bl2:aset bl2:opt 'mp_ctb nam))
          (bl2:fill-list "p_mp_ctb" (bl2:ctb-display-list) (bl2:idx-ci nam (bl2:ctb-value-list))))))))

;;; Windows folder browser. Returns the path, "" when cancelled, nil when the
;;; Shell object is unavailable.
(defun bl2:browse-folder (title / sh f r self)
  (setq sh (vl-catch-all-apply 'vlax-create-object (list "Shell.Application")))
  (if (or (null sh) (vl-catch-all-error-p sh))
    nil
    (progn
      (setq r "")
      (setq f (vl-catch-all-apply 'vlax-invoke (list sh 'BrowseForFolder 0 title 0)))
      (if (and f (not (vl-catch-all-error-p f)) (= (type f) 'VLA-OBJECT))
        (progn
          (setq self (bl2:get f 'Self))
          (if self (setq r (bl2:str (bl2:get self 'Path))))
          (vl-catch-all-apply 'vlax-release-object (list f))))
      (vl-catch-all-apply 'vlax-release-object (list sh))
      r)))

(defun bl2:mp-pick-dir (/ dir fn)
  (setq dir (bl2:browse-folder (bl2:t "MP_LBL_SAVE")))
  (if (null dir)
    (progn
      (setq fn (vl-catch-all-apply 'getfiled
                 (list (bl2:t "MP_LBL_SAVE") (strcat (bl2:aget bl2:opt 'mp_dir) "\\Plot.pdf") "pdf" 1)))
      (setq dir (if (and fn (not (vl-catch-all-error-p fn)) (= (type fn) 'STR) (/= fn ""))
                  (vl-filename-directory fn)
                  ""))))
  (while (and (> (strlen dir) 3) (member (substr dir (strlen dir) 1) '("\\" "/")))
    (setq dir (substr dir 1 (1- (strlen dir)))))
  (if (/= dir "")
    (progn
      (setq bl2:opt (bl2:aset bl2:opt 'mp_dir dir))
      (bl2:tile-set "e_mp_dir" dir))))

(defun bl2:setup-mplot-dialog (/ curblk curlay curctb vlist mth srt)
  (setq curblk (bl2:str (bl2:aget bl2:opt 'block))
        curlay (bl2:str (bl2:aget bl2:opt 'mp_layer))
        curctb (bl2:str (bl2:aget bl2:opt 'mp_ctb))
        vlist  (bl2:ctb-value-list)
        mth (bl2:first (list (bl2:aget bl2:opt 'mp_method) 0))
        srt (bl2:first (list (bl2:aget bl2:opt 'mp_sort) 0))
        bl2:mpkey nil)
  (if (and bl2:blklist (or (= curblk "") (not (bl2:pos-ci curblk bl2:blklist))))
    (setq curblk (car bl2:blklist) bl2:opt (bl2:aset bl2:opt 'block curblk)))
  (if (and bl2:laylist (or (= curlay "") (not (bl2:pos-ci curlay bl2:laylist))))
    (setq curlay (car bl2:laylist) bl2:opt (bl2:aset bl2:opt 'mp_layer curlay)))
  (if (and vlist (or (= curctb "") (not (bl2:pos-ci curctb vlist))))
    (setq curctb (car vlist) bl2:opt (bl2:aset bl2:opt 'mp_ctb curctb)))
  (bl2:mp-apply-labels)
  (bl2:fill-list "p_mp_dev" bl2:devlist (bl2:idx (bl2:aget bl2:opt 'device) bl2:devlist))
  (bl2:fill-list "p_mp_sheet" '("A0" "A1" "A2" "A3" "A4")
                 (bl2:idx (bl2:aget bl2:opt 'mp_sheet) '("A0" "A1" "A2" "A3" "A4")))
  (bl2:fill-list "p_mp_ctb" (bl2:ctb-display-list) (bl2:idx-ci curctb vlist))
  (bl2:fill-list "p_mp_blk" (if bl2:blklist bl2:blklist (list (bl2:t "MSG_NONE")))
                 (bl2:idx-ci curblk bl2:blklist))
  (bl2:fill-list "p_mp_layer" bl2:laylist (bl2:idx-ci curlay bl2:laylist))
  (bl2:fill-list "p_mp_orient"
                 (list (bl2:t "AUTO") (bl2:t "LAND") (bl2:t "PORT"))
                 (bl2:idx (bl2:aget bl2:opt 'mp_orient) '("Auto" "Landscape" "Portrait")))
  (bl2:tile-set "r_mp_blk"    (if (= mth 0) "1" "0"))
  (bl2:tile-set "r_mp_rect"   (if (= mth 1) "1" "0"))
  (bl2:tile-set "r_mp_all"    (if (= mth 2) "1" "0"))
  (bl2:tile-set "e_mp_copies" (itoa (bl2:aget bl2:opt 'mp_copies)))
  (bl2:tile-set "t_mp_all"    (if (bl2:aget bl2:opt 'mp_all) "1" "0"))
  (bl2:tile-set "r_mp_fit"    (if (bl2:aget bl2:opt 'mp_fit) "1" "0"))
  (bl2:tile-set "r_mp_cust"   (if (bl2:aget bl2:opt 'mp_fit) "0" "1"))
  (bl2:fill-list "p_mp_scsel" bl2:scale-names
                 (bl2:idx (bl2:aget bl2:opt 'mp_scsel) bl2:scale-names))
  (bl2:tile-set "e_mp_scval"  (rtos (bl2:first (list (bl2:aget bl2:opt 'mp_scval) 100.0)) 2 0))
  (bl2:fill-list "p_mp_scunit"
                 (list (bl2:t "UNIT_AUTO") (bl2:t "UNIT_M") (bl2:t "UNIT_CM") (bl2:t "UNIT_MM") (bl2:t "UNIT_IN"))
                 (bl2:idx (bl2:aget bl2:opt 'mp_scunit) '("Auto" "m" "cm" "mm" "inch")))
  (bl2:tile-set "r_mp_multi"   (if (bl2:aget bl2:opt 'mp_single) "0" "1"))
  (bl2:tile-set "r_mp_single"  (if (bl2:aget bl2:opt 'mp_single) "1" "0"))
  (bl2:tile-set "e_mp_dir"     (bl2:aget bl2:opt 'mp_dir))
  (bl2:tile-set "t_mp_openpdf" (if (bl2:aget bl2:opt 'mp_openpdf) "1" "0"))
  (bl2:tile-set "r_mp_s_norm"  (if (= srt 0) "1" "0"))
  (bl2:tile-set "r_mp_s_ltr"   (if (= srt 1) "1" "0"))
  (bl2:tile-set "r_mp_s_rtl"   (if (= srt 2) "1" "0"))
  (bl2:tile-set "r_mp_s_ttb"   (if (= srt 3) "1" "0"))
  (bl2:fill-list "p_fr_sheet" '("A0" "A1" "A2" "A3" "A4")
                 (bl2:idx (bl2:aget bl2:opt 'fr_sheet) '("A0" "A1" "A2" "A3" "A4")))
  (bl2:fill-list "p_fr_scale" bl2:scale-names
                 (bl2:idx (bl2:aget bl2:opt 'fr_scale) bl2:scale-names))
  (bl2:fill-list "p_fr_unit"
                 (list (bl2:t "UNIT_AUTO") (bl2:t "UNIT_M") (bl2:t "UNIT_CM") (bl2:t "UNIT_MM") (bl2:t "UNIT_IN"))
                 (bl2:idx (bl2:aget bl2:opt 'fr_unit) '("Auto" "m" "cm" "mm" "inch")))
  (bl2:fill-list "p_fr_orient"
                 (list (bl2:t "LAND") (bl2:t "PORT"))
                 (bl2:idx (bl2:aget bl2:opt 'fr_orient) '("Landscape" "Portrait")))
  (bl2:fill-list "p_fr_info"
                 (list (bl2:t "INF_RIGHT") (bl2:t "INF_LEFT") (bl2:t "INF_BOTTOM") (bl2:t "INF_NONE"))
                 (bl2:idx (bl2:aget bl2:opt 'fr_info) '("Right" "Left" "Bottom" "None")))
  (bl2:tile-set "r_fr_poly" (if (= (bl2:aget bl2:opt 'fr_type) 1) "0" "1"))
  (bl2:tile-set "r_fr_blk"  (if (= (bl2:aget bl2:opt 'fr_type) 1) "1" "0"))
  (bl2:mp-update-modes)
  ;; Page 3 Actions
  (action_tile "p_mp_dev"
    "(if bl2:devlist (setq bl2:opt (bl2:aset bl2:opt 'device (nth (atoi $value) bl2:devlist))))")
  (action_tile "p_mp_sheet"
    "(setq bl2:opt (bl2:aset bl2:opt 'mp_sheet (nth (atoi $value) '(\"A0\" \"A1\" \"A2\" \"A3\" \"A4\"))))")
  (action_tile "p_mp_ctb"
    "(setq bl2:opt (bl2:aset bl2:opt 'mp_ctb (nth (atoi $value) (bl2:ctb-value-list))))")
  (action_tile "b_mp_ctbedit"
    "(bl2:edit-ctb (bl2:aget bl2:opt 'mp_ctb))")
  (action_tile "b_mp_ctbadd"
    "(bl2:mp-add-ctb)")
  (action_tile "r_mp_blk"
    "(setq bl2:opt (bl2:aset bl2:opt 'mp_method 0)) (bl2:mp-update-modes)")
  (action_tile "r_mp_rect"
    "(setq bl2:opt (bl2:aset bl2:opt 'mp_method 1)) (bl2:mp-update-modes)")
  (action_tile "r_mp_all"
    "(setq bl2:opt (bl2:aset bl2:opt 'mp_method 2)) (bl2:mp-update-modes)")
  (action_tile "p_mp_blk"
    "(if bl2:blklist (setq bl2:opt (bl2:aset bl2:opt 'block (nth (atoi $value) bl2:blklist)))) (bl2:mp-update-modes)")
  (action_tile "b_mp_pickblk"
    "(bl2:mp-harvest) (done_dialog 3)")
  (action_tile "p_mp_layer"
    "(if bl2:laylist (setq bl2:opt (bl2:aset bl2:opt 'mp_layer (nth (atoi $value) bl2:laylist)))) (bl2:mp-update-modes)")
  (action_tile "b_mp_picklay"
    "(bl2:mp-harvest) (done_dialog 4)")
  (action_tile "p_mp_orient"
    "(setq bl2:opt (bl2:aset bl2:opt 'mp_orient (nth (atoi $value) '(\"Auto\" \"Landscape\" \"Portrait\"))))")
  (action_tile "t_mp_all"
    "(setq bl2:opt (bl2:aset bl2:opt 'mp_all (= $value \"1\")))")
  (action_tile "e_mp_copies"
    "(bl2:mp-harvest)")
  (action_tile "r_mp_fit"
    "(setq bl2:opt (bl2:aset bl2:opt 'mp_fit T)) (bl2:mp-update-modes)")
  (action_tile "r_mp_cust"
    "(setq bl2:opt (bl2:aset bl2:opt 'mp_fit nil)) (bl2:mp-update-modes)")
  (action_tile "p_mp_scsel"
    "(setq bl2:opt (bl2:aset bl2:opt 'mp_scsel (nth (atoi $value) bl2:scale-names)) bl2:opt (bl2:aset bl2:opt 'mp_scval (bl2:scale-val (bl2:aget bl2:opt 'mp_scsel)))) (bl2:tile-set \"e_mp_scval\" (rtos (bl2:aget bl2:opt 'mp_scval) 2 0)) (bl2:mp-harvest)")
  (action_tile "e_mp_scval"
    "(bl2:mp-harvest)")
  (action_tile "p_mp_scunit"
    "(bl2:mp-harvest)")
  (action_tile "r_mp_multi"
    "(setq bl2:opt (bl2:aset bl2:opt 'mp_single nil))")
  (action_tile "r_mp_single"
    "(setq bl2:opt (bl2:aset bl2:opt 'mp_single T))")
  (action_tile "t_mp_openpdf"
    "(setq bl2:opt (bl2:aset bl2:opt 'mp_openpdf (= $value \"1\")))")
  (action_tile "e_mp_dir"
    "(bl2:mp-harvest)")
  (action_tile "b_mp_dir"
    "(bl2:mp-pick-dir)")
  (action_tile "b_mp_opendir"
    "(bl2:mp-harvest) (bl2:open-output-dir (bl2:aget bl2:opt 'mp_dir))")
  (action_tile "r_mp_s_norm"
    "(setq bl2:opt (bl2:aset bl2:opt 'mp_sort 0))")
  (action_tile "r_mp_s_ltr"
    "(setq bl2:opt (bl2:aset bl2:opt 'mp_sort 1))")
  (action_tile "r_mp_s_rtl"
    "(setq bl2:opt (bl2:aset bl2:opt 'mp_sort 2))")
  (action_tile "r_mp_s_ttb"
    "(setq bl2:opt (bl2:aset bl2:opt 'mp_sort 3))")
  (action_tile "p_fr_sheet"
    "(setq bl2:opt (bl2:aset bl2:opt 'fr_sheet (nth (atoi $value) '(\"A0\" \"A1\" \"A2\" \"A3\" \"A4\")))) (bl2:mp-update-frinfo)")
  (action_tile "p_fr_scale"
    "(setq bl2:opt (bl2:aset bl2:opt 'fr_scale (nth (atoi $value) bl2:scale-names))) (bl2:mp-update-frinfo)")
  (action_tile "p_fr_unit"
    "(setq bl2:opt (bl2:aset bl2:opt 'fr_unit (nth (atoi $value) '(\"Auto\" \"m\" \"cm\" \"mm\" \"inch\")))) (bl2:mp-update-frinfo)")
  (action_tile "p_fr_orient"
    "(setq bl2:opt (bl2:aset bl2:opt 'fr_orient (nth (atoi $value) '(\"Landscape\" \"Portrait\")))) (bl2:mp-update-frinfo)")
  (action_tile "p_fr_info"
    "(setq bl2:opt (bl2:aset bl2:opt 'fr_info (nth (atoi $value) '(\"Right\" \"Left\" \"Bottom\" \"None\")))) (bl2:mp-update-frinfo)")
  (action_tile "r_fr_poly"
    "(setq bl2:opt (bl2:aset bl2:opt 'fr_type 0)) (bl2:mp-update-frinfo)")
  (action_tile "r_fr_blk"
    "(setq bl2:opt (bl2:aset bl2:opt 'fr_type 1)) (bl2:mp-update-frinfo)")
  (action_tile "b_fr_ins"
    "(bl2:mp-harvest) (done_dialog 11)")
  (action_tile "b_mp_help"
    "(bl2:open-help)")
  (action_tile "b_mp_lang"
    "(bl2:mp-harvest) (setq bl2:opt (bl2:aset bl2:opt 'lang (if (= (bl2:aget bl2:opt 'lang) \"AR\") \"EN\" \"AR\"))) (done_dialog 9)")
  (action_tile "b_mp_p1"
    "(bl2:mp-harvest) (done_dialog 1)")
  (action_tile "b_mp_p2"
    "(bl2:mp-harvest) (done_dialog 2)")
  (action_tile "b_mp_pdf"
    "(bl2:mp-harvest) (done_dialog 12)")
  (action_tile "b_mp_run"
    "(bl2:mp-harvest) (done_dialog 8)")
  (action_tile "b_mp_close"
    "(done_dialog 0)"))

;;; ============================================================================
;;; 13. Dialog Runners, Error Handler & Unified 3-Page State Machine
;;; ============================================================================

(defun bl2:run-mgr-gui (doc / path dcl status)
  (setq status 9)
  (while (= status 9)
    (setq path (bl2:write-dcl))
    (if (null path)
      (setq status 0)
      (progn
        (setq dcl (load_dialog path))
        (if (or (null dcl) (< dcl 0))
          (progn
            (vl-catch-all-apply 'vl-file-delete (list path))
            (setq status 0))
          (progn
            (if (not (new_dialog "bl2la_mgr" dcl))
              (setq status 0)
              (progn
                (bl2:setup-mgr-dialog doc)
                (setq status (start_dialog))))
            (unload_dialog dcl)
            (vl-catch-all-apply 'vl-file-delete (list path)))))))
  status)

(defun bl2:run-mplot-gui (/ path dcl status)
  (setq status 9)
  (while (member status '(3 4 9 11))
    (setq path (bl2:write-dcl))
    (if (null path)
      (setq status 0)
      (progn
        (setq dcl (load_dialog path))
        (if (or (null dcl) (< dcl 0))
          (progn
            (vl-catch-all-apply 'vl-file-delete (list path))
            (setq status 0))
          (progn
            (if (not (new_dialog "bl2la_mplot" dcl))
              (setq status 0)
              (progn
                (bl2:setup-mplot-dialog)
                (setq status (start_dialog))
                (cond
                  ((= status 3)
                   (bl2:pick-block-onscreen)
                   (setq bl2:opt (bl2:aset bl2:opt 'mp_method 0)))
                  ((= status 4)
                   (bl2:pick-layer-onscreen))
                  ((= status 11)
                   (bl2:mp-insert-frames (cadr (bl2:acad-doc)))))))
            (unload_dialog dcl)
            (vl-catch-all-apply 'vl-file-delete (list path)))))))
  status)

(defun bl2:run-creator-gui (/ status path dcl)
  (setq status 9)
  (while (member status '(3 9 14 15 16 17))
    (setq path (bl2:write-dcl))
    (if (null path)
      (progn (princ "\nBL2LA: Failed to write temporary DCL file.") (setq status 0))
      (progn
        (setq dcl (load_dialog path))
        (if (or (null dcl) (< dcl 0))
          (progn
            (vl-catch-all-apply 'vl-file-delete (list path))
            (princ "\nBL2LA: Failed to load DCL dialog.")
            (setq status 0))
          (progn
            (if (not (new_dialog "bl2la_dlg" dcl))
              (setq status 0)
              (progn
                (bl2:setup-dialog)
                (setq status (start_dialog))
                (cond
                  ((= status 3)
                   (bl2:pick-block-onscreen))
                  ((= status 14)
                   ;; Separated: Pick Titleblock & Empty Area ONLY and return to dialog
                   (bl2:pick-tb-and-area))
                  ((= status 17)
                   ;; Pick Empty Area ONLY inside current Titleblock
                   (bl2:pick-tb-empty-area-only))
                  ((= status 15)
                   (bl2:pick-tb-plans-window))
                  ((= status 16)
                   (bl2:pick-tb-plan-manual)))))
            (unload_dialog dcl)
            (vl-catch-all-apply 'vl-file-delete (list path)))))))
  status)

;;; Restores every system variable the tool may have changed
(defun bl2:restore-env ()
  (bl2:restore-nopale)
  (if bl2:s-cmd (bl2:setvar "CMDECHO" bl2:s-cmd))
  (if (numberp bl2:s-bgp) (bl2:setvar "BACKGROUNDPLOT" bl2:s-bgp))
  (if bl2:s-lcv (bl2:setvar "LAYOUTCREATEVIEWPORT" bl2:s-lcv))
  (if bl2:s-spf (bl2:setvar "SHOWPAGESETUPFORNEWLAYOUTS" bl2:s-spf))
  (if (and bl2:s-undo bl2:s-doc)
    (vl-catch-all-apply 'vla-EndUndoMark (list bl2:s-doc)))
  (setq bl2:s-bgp nil bl2:s-lcv nil bl2:s-spf nil bl2:s-undo nil))

(defun bl2:on-error (msg)
  (if (and msg (not (wcmatch (strcase msg) "*BREAK*,*CANCEL*,*EXIT*")))
    (princ (strcat "\nBL2LA error: " msg)))
  (bl2:restore-env)
  (setq *error* bl2:olderr)
  (princ))

;;; Shared 3-page application runner:
;;;   startpage = 1 (Layout Creator - BL2LA)
;;;   startpage = 3 (Direct Model Plot - PP)
(defun bl2:main (startpage / pair acad doc oldcmd oldtab oldtile oldlay
                 page act mact mpact created items res msg)
  (setq pair (bl2:acad-doc))
  (if (null pair)
    (princ "\nBL2LA: AutoCAD ActiveX interface is unavailable.")
    (progn
      (setq acad (car pair)
            doc (cadr pair)
            oldcmd (bl2:getvar "CMDECHO")
            oldtab (bl2:getvar "CTAB")
            oldtile (bl2:getvar "TILEMODE")
            oldlay (bl2:getvar "CLAYER")
            bl2:opt (bl2:load-opt)
            bl2:mmu (bl2:mm-per-unit doc)
            bl2:devlist (bl2:devices doc)
            bl2:stylist (bl2:styles doc)
            bl2:blklist (bl2:model-block-names)
            bl2:laylist (bl2:layer-names doc)
            bl2:ctblist (bl2:ctb-names doc)
            bl2:taglist nil
            bl2:existing (bl2:existing-layouts doc)
            bl2:overrides nil
            bl2:tb-obj nil
            bl2:tb-name ""
            bl2:tb-bounds nil
            bl2:tb-rel nil
            bl2:tb-attrs nil
            bl2:tb-plans nil
            bl2:base nil
            bl2:items nil
            bl2:sel 0
            bl2:msel '(0)
            bl2:mdev ""
            bl2:mpkey nil
            bl2:mpcnt 0
            bl2:s-cmd oldcmd
            bl2:s-bgp nil
            bl2:s-lcv nil
            bl2:s-spf nil
            bl2:s-undo nil
            bl2:s-doc doc
            bl2:olderr *error*
            *error* bl2:on-error
            created nil
            page startpage)
      (if (null bl2:devlist) (setq bl2:devlist '("DWG To PDF.pc3")))
      (setq bl2:opt (bl2:aset bl2:opt 'device
                      (bl2:default-device (bl2:aget bl2:opt 'device) bl2:devlist))
            bl2:mdev (bl2:aget bl2:opt 'device))
      (bl2:setvar "CMDECHO" 0)
      ;; PSTYLEMODE 0 = STB drawing: the CTB list is not valid there
      (if (equal (bl2:getvar "PSTYLEMODE") 0)
        (alert (bl2:t "MSG_STB")))
      (while (> page 0)
        (cond
          ;; Page 1: Layout Creator
          ((= page 1)
           (setq act (bl2:run-creator-gui))
           (cond
             ((= act 1)
              (bl2:save-opt bl2:opt)
              (if (null bl2:items)
                (progn (alert (bl2:t "MSG_NOBLK")) (setq page 0))
                (progn
                  (setq items (if (bl2:aget bl2:opt 'one) (list (car bl2:items)) bl2:items)
                        res (bl2:create-all acad doc items bl2:opt)
                        created T
                        msg (strcat "\n" (bl2:t "MSG_DONE") " -> "
                                    (bl2:t "MSG_OKCNT") ": " (itoa (car res))
                                    " | " (bl2:t "MSG_ERRCNT") ": " (itoa (cadr res))))
                  (princ msg)
                  (if (caddr res)
                    (foreach e (caddr res) (princ (strcat "\n  - " e))))
                  (setq page (if (bl2:aget bl2:opt 'automgr) 2 0)))))
             ((= act 2)
              (bl2:save-opt bl2:opt)
              (setq page 2))
             ((= act 7)
              (bl2:save-opt bl2:opt)
              (setq page 3))
             (T
              (setq page 0))))
          ;; Page 2: Layout & Plot Manager
          ((= page 2)
           (setq mact (bl2:run-mgr-gui doc)
                 created T)
           (cond
             ((= mact 1)
              (setq bl2:existing (bl2:existing-layouts doc)
                    page 1))
             ((= mact 7)
              (setq page 3))
             ((= mact 4)
              (bl2:plot-layouts doc nil)
              (setq page 0))
             ((= mact 6)
              (bl2:plot-layouts doc bl2:msel)
              (setq page 0))
             ((= mact 5)
              (bl2:setvar "CMDECHO" oldcmd)
              (bl2:open-publish doc)
              (setq page 0))
             ((= mact 10)
              (bl2:publish-multipdf doc)
              (setq page 0))
             (T
              (setq page 0))))
          ;; Page 3: Direct Model Space Batch Plotter (PP)
          ((= page 3)
           (setq mpact (bl2:run-mplot-gui))
           (cond
             ((= mpact 1)
              (bl2:save-opt bl2:opt)
              (setq page 1))
             ((= mpact 2)
              (bl2:save-opt bl2:opt)
              (setq page 2))
             ((= mpact 8)
              (bl2:save-opt bl2:opt)
              (setq created T)
              (bl2:mp-execute acad doc bl2:opt nil)
              (setq page 0))
             ((= mpact 12)
              (bl2:save-opt bl2:opt)
              (setq created T)
              (bl2:mp-execute acad doc bl2:opt T)
              (setq page 0))
             (T
              (setq page 0))))))
      (if (not created)
        (progn
          (if (numberp oldtile) (bl2:setvar "TILEMODE" oldtile))
          (if (and (numberp oldtile) (= oldtile 0) oldtab)
            (bl2:setvar "CTAB" oldtab))))
      (bl2:restore-env)
      (setq *error* bl2:olderr)
      (if (= (type oldlay) 'STR) (bl2:setvar "CLAYER" oldlay))))
  (princ))

;;; Command 1: BL2LA -> Opens Page 1 (Layout Creator)
(defun c:BL2LA ()
  (bl2:main 1))

;;; Command 2: PP -> Shortcut that opens Page 3 (Direct Model Plotter)
(defun c:PP ()
  (bl2:main 3))

;;; Silent Arabic keyboard alias for PP (حح) - not shown in welcome message
(defun c:حح ()
  (bl2:main 3))

(princ (strcat "\nBL2LA v" bl2:ver " loaded. Commands: BL2LA (Layout Creator), PP (Direct Model Plot), BL2PRESET (Presets)."))
(princ)
