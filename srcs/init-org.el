;; -*- lexical-binding: t; -*-
;; ;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Filename: init-org.el
;; Description: Ref: https://www.i3s.unice.fr/~malapert/emacs_orgmode.html
;; Author: Mateo Rodriguez Ripolles (teorodrip@posteo.net)
;; Maintainer: 
;; Created: mar sep  6 11:45:11 2022 (+0200)
;; Last-Updated: Fri May  1 14:08:57 2026 (+0200)
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; Org roam
(use-package org-roam
  :custom
  (org-roam-directory "~/.org-roam")
  :config
  (org-roam-db-autosync-mode)
  :bind
  ("C-c n i" . org-roam-node-insert)
  ("C-c n f" . org-roam-node-find)
  ("C-c n c" . org-roam-capture))


(defun my/org-roam-git-sync ()
  (let ((current-file (buffer-file-name)))
    (when (org-roam-db-query `[:select id :from nodes :where (= file ,current-file)])
      (setq gac-automatically-push-p t)
      (git-auto-commit-mode))))

(use-package git-auto-commit-mode
  :after org-roam
  :hook (org-mode . my/org-roam-git-sync))

(with-eval-after-load 'org
  (setq org-startup-truncated nil
	org-return-follows-link t
	org-duration-format 'h:mm
	org-clock-persist nil))

;;----------------------------------------------------------------------------
;; Fonts: proportional font for prose, monospace for code blocks, inline
;; code, tables and other alignment-sensitive elements.
;;----------------------------------------------------------------------------

(use-package org-bullets
  :hook (org-mode . org-bullets-mode))

(use-package org-appear
  :hook (org-mode . org-appear-mode)
  :config
  (setq org-hide-emphasis-markers t
	org-appear-autoentities t
	org-appear-autosubmarkers t
	org-pretty-entities t))

(custom-set-faces
 '(org-block ((t (:background "#1C1F26"))))
 '(org-block-begin-line ((t (:background "#252A33"))))
 '(org-block-end-line ((t (:background "#252A33"))))
 '(org-document-title ((t (:inherit bold :height 2.1))))
 '(org-level-1 ((t (:foreground "#b48ead" :inherit bold :height 1.8))))
 '(org-level-2 ((t (:foreground "#a3be8c" :inherit bold :height 1.4))))
 '(org-level-3 ((t (:foreground "#ebcb8b" :inherit bold :height 1.1))))
 '(org-level-4 ((t (:foreground "#d08770" :inherit bold :height 1))))
 '(org-level-5 ((t (:foreground "#bf616a" :inherit bold :height 1)))))

(use-package mixed-pitch
  :hook (org-mode . mixed-pitch-mode)
  :config
  ;; Slightly larger than the default face (Mononoki 11) since
  ;; proportional fonts read smaller at the same height.
  (set-face-attribute 'variable-pitch nil
		      :family "PP Palma Spaced"
		      :weight 'regular
		      :height 1.1)
  (setopt mixed-pitch-set-height t)
  ;; Keep monospace where alignment matters.  This extends the defaults
  ;; of `mixed-pitch-fixed-pitch-faces' with the Org block machinery.
  (dolist (face '(org-block org-block-begin-line org-block-end-line
			    org-code org-verbatim org-table org-formula
			    org-special-keyword org-property-value org-drawer
			    org-meta-line org-checkbox))
    (add-to-list 'mixed-pitch-fixed-pitch-faces face)))

(defun my/org-clock-table-report-hours ()
  (interactive)
  (let ((org-clock-clocktable-default-properties
	 '(:scope subtree
		  :maxlevel 4
		  :link t
		  :formatter my/org-table-clock-report-formatter)))
    (org-clock-report)))

(defun mmss-to-decimal (time-str)
  (when (string-match "\\`\\([0-9]+\\):\\([0-9]+\\)\\'" time-str)
    (let ((min (string-to-number (match-string 1 time-str)))
          (sec (string-to-number (match-string 2 time-str))))
      (+ min (/ sec 60.0)))))

(defun my/org-table-clock-report-formatter (&rest args)
  "Custom clocktable formatter that adds EUR column."
  (let ((pay-rate 14)
	default-table
	(not-paid-sum 0)
	(worked-hours-sum 0)
	(y-pos 4)
	;; Add helper to get x y position
	(get-val #'(lambda (l x y)
		     (nth y (nth x l)))))
    (with-temp-buffer
      (apply #'org-clocktable-write-default args)
      (goto-char (org-table-begin))
      (setq default-table (org-table-to-lisp)))

    ;; Add the EUR column at end
    (nconc (nth 0 default-table) '("EUR"))

    ;; iterate in the rows starting at 4 (hline take 2 rows) until the end (-1 for pos)
    (cl-loop for x from 4 to (1- (length default-table)) do
	     (let ((y y-pos)
		   val
		   to-be-paid
		   (first-col (funcall get-val default-table x 0)))

	       (while (progn
			(setq val (funcall get-val default-table x y))
			(if (equal "" val) t nil))
		 (setq y (1- y)))

	       (setq to-be-paid (* pay-rate (mmss-to-decimal val)))

	       ;; Add the values to the EUR column
	       (nconc (nth x default-table)
		      `(,(format "%.2f" to-be-paid)))

	       ;; Compute what is left to be paid
	       (when (string-match "<[^>]+>\\(--<[^>]+>\\)?" first-col)
		 (unless (string-match "PAID" first-col)
		   (setq not-paid-sum (+ not-paid-sum to-be-paid))
		   (setq worked-hours-sum (+ worked-hours-sum (mmss-to-decimal val)))))))

    ;; Add the sum row at the end
    (nconc default-table
	   `(hline ("" "" "" " Total" ,(format "%.2f" worked-hours-sum) ,(format "%.2f" not-paid-sum))))
    ;; Regenerate the table from the list and insert
    (insert (orgtbl-to-orgtbl default-table nil))
    (org-table-align)))

(use-package org-roam-walker
  :straight (org-roam-walker :type git
			     :repo "ssh://git@hub.sealcode.org/source/org-roam-walker.git"))

(use-package org-mru-clock
  :bind*
  ("C-c C-x i" . org-mru-clock-in)
  ("C-c C-x o" . org-clock-out)
  ("C-c C-x j" . org-mru-clock-goto)
  :config
  (setq org-mru-clock-how-many 100))

(with-eval-after-load 'org-roam
  (setq org-publish-project-alist
	`(("org-roam-madvise"
	   :base-directory ,org-roam-directory
	   :base-extension "org"
	   :exclude ".*"
	   :include ("20260716140528-madvise.org")
	   :publishing-function (org-roam-walker-publish-to-md)
	   :publishing-directory "~/.org-publish/"
	   :completion-function (lambda (plist)
				  (let ((output-file (file-name-concat (plist-get plist :publishing-directory)
								       (file-name-with-extension (car (plist-get plist :include)) "md"))))
				    (copy-file output-file "/ssh:root@madvise:/volume/leafwiki/data/root/notas/mateo.md" t)
				    (delete-file output-file)))))))


(setq
 org-todo-keywords '((sequence "TODO(t)" "|" "DONE(d)" "CANCELED(c)"))
 org-log-done 'note)

(defun org-copy-region-as-markdown ()
  "Copy Org region as GitHub Flavoured Markdown using Pandoc.

Headings are shift automatically to level 2 and below.

JSON code blocks are marked as json instead of js-json."
  (interactive)
  (if (use-region-p)
      (let* (;; Get currently selected region
             (region (buffer-substring-no-properties
                      (region-beginning)
                      (region-end)))
             (text (with-temp-buffer
                     (org-mode)
                     ;; Accept headline up to level 9 to make sure Pandoc does not treat them as list items.
                     (insert "#+OPTIONS: H:9\n")
                     (insert region)
                     (goto-char (point-min))
                     ;; Replace js-json with json for wide compatiblity of JSON code blocks.
                     (while (re-search-forward "#\\+begin_src js-json" nil t)
                       (replace-match "#+begin_src json" nil nil))
                     (goto-char (point-min))
                     ;; Determine the level of the first Org heading for adjusting the heading shift.
                     (if (not (org-at-heading-p))
                         (org-next-visible-heading 1))
                     (list
                      (buffer-string)
                      (let ((level (org-current-level)))
                        (cond ((not level) 0)
                              ((> level 2) (* (- (org-current-level) 2) -1))
                              ((= level 1) 1)
                              (t 0))))))
             (org-file (make-temp-file "oxcm-" nil ".org" (car text)))
             (markdown (with-temp-buffer
                         (call-process
                          "pandoc"
                          nil t nil
                          (concat "--shift-heading-level-by=" (number-to-string (car (cdr text))))
                          "--wrap=none" "-f" "org" "-t" "gfm" "-o" "-" org-file)
                         (buffer-string))))
        (gui-set-selection 'CLIPBOARD markdown)
        (delete-file org-file))))

;; Example on configuring org-publish.
;; NOTE: Use org-<format>-publish, not org-<format>-export
;; (setq org-publish-project-alist
;;       `(("org-roam-madvise"
;; 	 :base-directory org-roam-directory
;; 	 :base-extension "org"
;; 	 :exclude ".*"
;; 	 :include ("20260716140528-madvise.org")
;; 	 :publishing-function (org-md-publish-to-md)
;; 	 :publishing-directory "~/.org-publish/"
;; 	 :completion-function (lambda (plist)
;; 				(rename-file (concat
;; 					      (plist-get plist :publishing-directory)
;; 					      (file-name-with-extension
;; 					       (car (plist-get plist :include)) "md"))
;; 					     (concat
;; 					      (plist-get plist :publishing-directory)
;; 					      "README.md")
;; 					     t)))))
;; 	("org-roam-walker"
;; 	 :base-directory "~/.org-roam/"
;; 	 :base-extension "org"
;; 	 :exclude ".*"
;; 	 :include ("20260209190229-org_roam_walker.org")
;; 	 :publishing-function (org-md-publish-to-md)
;; 	 :publishing-directory "~/workspace/org-roam-walker/"
;; 	 :completion-function (lambda (plist)
;; 				(rename-file (concat
;; 					      (plist-get plist :publishing-directory)
;; 					      (file-name-with-extension
;; 					       (car (plist-get plist :include)) "md"))
;; 					     (concat
;; 					      (plist-get plist :publishing-directory)
;; 					      "README.md")
;; 					     t)))))

(provide 'init-org)
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;; init-org.el ends here
