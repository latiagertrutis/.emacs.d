;; -*- lexical-binding: t; -*-

(use-package oauth2)

(use-package calfw)
(use-package calfw-org)

(with-eval-after-load 'org-roam
  (setq org-agenda-files (directory-files org-roam-directory t ".*\.org"))
  (defconst org-caldav-personal-entry-file
    (expand-file-name "20261003004434-personal_calendar_entries.org" org-roam-directory))
  (defconst org-caldav-personal-inbox-file
    (expand-file-name "20261003004340-personal_calendar_inbox.org" org-roam-directory))
  (defconst org-caldav-work-entry-file
    (expand-file-name "20261020110729-madvise_calendar_entries.org" org-roam-directory))
  (defconst org-caldav-work-inbox-file
    (expand-file-name "20261003004400-madvise_calendar_inbox.org" org-roam-directory)))

(defvar org-caldav-sync-in-progress nil
  "Non-nil while an org-caldav sync is running.")

(defun org-caldav-sync--prevent-reentry (original-function &rest args)
  "Prevent nested calls to `org-caldav-sync'."
  (if org-caldav-sync-in-progress
      (message "Skipping nested org-caldav sync")
    (let ((org-caldav-sync-in-progress t))
      (apply original-function args))))

(defconst org-caldav-personal-state-directory
  (expand-file-name "org-caldav/personal/" user-emacs-directory))
(defconst org-caldav-madvise-state-directory
  (expand-file-name "org-caldav/madvise/" user-emacs-directory))
(make-directory org-caldav-personal-state-directory t)
(make-directory org-caldav-madvise-state-directory t)

(defun my/org-caldav-list-all-files ()
  (apply #'append
         (mapcar (lambda (calendar)
                   (append
                    (plist-get calendar :files)
                    (list (plist-get calendar :inbox))))
                 org-caldav-calendars)))

(defun my/org-roam-include-node-p ()
  "Return non-nil for nodes outside the configured CalDAV files."
  (let* ((file (buffer-file-name))
         (calendar-files (my/org-caldav-list-all-files)))
    (not (member file calendar-files))))

(use-package org-caldav
  :after (oauth2 org-roam)
  :config
  (advice-add 'org-caldav-sync :around #'org-caldav-sync--prevent-reentry)
  (setq
   org-caldav-calendars
   `((:url "https://posteo.de:8443/calendars/teorodrip"
	   :calendar-id "default"
	   :caldav-save-directory ,org-caldav-personal-state-directory
	   :inbox ,org-caldav-personal-inbox-file
	   :files (,org-caldav-personal-entry-file))
     (:url "https://posteo.de:8443/calendars/madvise"
	   :calendar-id "default"
	   :caldav-save-directory ,org-caldav-madvise-state-directory
	   :inbox ,org-caldav-work-inbox-file
	   :files (,org-caldav-work-entry-file)))
   org-caldav-delete-calendar-entries 'always
   org-caldav-delete-org-entries 'always
   org-caldav-debug-level 1
   org-caldav-show-sync-results nil
   org-caldav-resume-aborted 'never
   org-icalendar-timezone "Europe/Madrid"
   org-roam-db-node-include-function #'my/org-roam-include-node-p))

(defun org-caldav-sync-personal ()
  (interactive)
  (let ((auth-sources '("~/.authinfo.personal"))
        ;; Auth-source caches results by query, not by `auth-sources'.
        ;; URL Basic auth also caches credentials.  Don't let one account's
        ;; credentials leak into the next sync on the same host.
	(auth-source-do-cache nil)
        (url-http-real-basic-auth-storage nil))
    (org-caldav-sync-calendar (nth 0 org-caldav-calendars))))

(defun org-caldav-sync-madvise ()
  (interactive)
  (let ((auth-sources '("~/.authinfo.madvise"))
        ;; Auth-source caches results by query, not by `auth-sources'.
        ;; URL Basic auth also caches credentials.  Don't let one account's
        ;; credentials leak into the next sync on the same host.
	(auth-source-do-cache nil)
        (url-http-real-basic-auth-storage nil))
    (org-caldav-sync-calendar (nth 1 org-caldav-calendars))))

(defun org-caldav-sync-all ()
  (interactive)
  (org-caldav-sync-madvise)
  (org-caldav-sync-personal))

;; Add keymap only on calendar files
(defun my/org-caldav-sync-calendar-files ()
  "Sync files only if they are one of the watched in any calendar"
  (interactive)
  (let* ((file (buffer-file-name))
         (files (my/org-caldav-list-all-files)))
    (when (member file files)
      (org-caldav-sync-all))))

(keymap-global-set "C-c c s" #'org-caldav-sync-all)
(keymap-global-set "C-c c p" (lambda () (interactive)(find-file org-caldav-personal-entry-file)))
(keymap-global-set "C-c c w" (lambda () (interactive)(find-file org-caldav-work-entry-file)))
(keymap-set org-mode-map "C-c c s" #'my/org-caldav-sync-calendar-files)
(keymap-global-set "C-c a" 'org-agenda)

(setq
 org-agenda-start-on-weekday nil
 org-agenda-start-day "-7d"
 org-agenda-span 'month)

(defface my/org-agenda-personal-face
  '((t :foreground "#50fa7b"))
  "Face for personal calendar entries.")

(defface my/org-agenda-madvise-face
  '((t :foreground "#bd93f9"))
  "Face for Madvise calendar entries.")

(with-eval-after-load 'org-agenda
  (set-face-attribute 'org-agenda-date-today nil
		      :height 1.5
		      :weight 'bold
		      :background "#5e81ac"
		      :foreground "#ebcb8b"
		      :box "#ebcb8b"
		      :extend t)
  (set-face-attribute 'org-agenda-date nil
		      :height 1.5
		      :weight 'bold)
  (set-face-attribute 'org-agenda-date-weekend nil
		      :height 1.5
		      :weight 'bold))

(defun my/org-agenda-color-by-source ()
  (let ((inhibit-read-only t))
    (save-excursion
      (goto-char (point-min))
      (while (< (point) (point-max))
        (let* ((category (get-text-property (point) 'org-category))
               (face
                (cond
                 ((and category (string-match-p "Personal" category))
                  'my/org-agenda-personal-face)
                 ((and category (string-match-p "Madvise" category))
                  'my/org-agenda-madvise-face))))
          (when face
            (add-face-text-property
             (line-beginning-position) (line-end-position) face)))
        (forward-line 1)))))

(add-hook 'org-agenda-finalize-hook #'my/org-agenda-color-by-source)

(provide 'init-org-calendar)
