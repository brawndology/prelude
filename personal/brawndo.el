;;; brawndo.el --- it has what developers crave -*- lexical-binding: t -*-
;;; Commentary:
;;; Code:

;; TODO: see if we can figure out how to get sonarlint working again..

;; TODO: figure out package order for org stuff so that we can defer
;; TODO: configure prelude module for ai stuff?

;; TODO: split into multiple files like purcell? / seperate files for lsp/eglot
;; TODO: mess with prelude forge stuff later...see how it compares to my tools
;; TODO: setup lsp and paredit for elisp
;; TODO: FIX YASNIPPET CONFIG
;; TODO consider perspective.el

;; NOTE: use-package decls can be nested in addition to specifying :after
;; NOTE: C-o inserts line...interesting....need to remember crux stuff M-o
;; NOTE: C-x C-l downcase region....also rember mark popping with C-SPACE

;;------------------------------------------------------------------------------
;; Bootstrapping
;;------------------------------------------------------------------------------

(eval-when-compile
  (require 'use-package))

(use-package emacs
  :custom
  (recenter-positions '(top middle bottom))
  (load-prefer-newer t)
  (help-window-select t)
  (warning-minimum-level :emergency)
  (use-package-always-ensure t)
  (use-package-always-demand (when (daemonp) t))

  (projectile-enable-cmake-presets t) ;; TODO maybe move this to projectile stanza?

  ;; (flycheck-global-modes '(not c-ts-mode c++-ts-mode c-mode c++-mode))

  (display-battery-mode t)
  (menu-bar-mode nil)
  (display-time-mode t)
  (global-display-line-numbers-mode nil)

  :hook (prog-mode . display-line-numbers-mode))

(use-package compile-angel
  :custom
  (compile-angel-verbose t)
  (compile-angel-on-load-mode nil)

  :config
  (push "/init.el" compile-angel-excluded-files)
  (push "/early-init.el" compile-angel-excluded-files)

  :hook
  (emacs-lisp-mode . compile-angel-on-save-local-mode))

(use-package paredit
  :hook (emacs-lisp-mode . paredit-mode)
  :config
  ;; Prevent smartparens from conflicting with paredit keys in elisp
  (with-eval-after-load 'smartparens
    (add-hook 'emacs-lisp-mode-hook #'turn-off-smartparens-mode)))

;;------------------------------------------------------------------------------
;; User Interface
;;------------------------------------------------------------------------------

(use-package cyberpunk-theme
  ;; :init (disable-theme 'zenburn)
  :config (load-theme 'cyberpunk t)
  :custom-face
  (line-number ((t (:inherit (shadow default) :foreground "#9fc59f"))))
  (line-number-current-line ((t (:inherit line-number :background "#333333")))))

(use-package mood-line
  :config (mood-line-mode)) ;; NOTE use-package delight?

(use-package vterm
  :bind ("C-x m" . vterm))

(use-package helm
  :custom (helm-move-to-line-cycle-in-source nil)) ;; no C-o to move to next source

(use-package shackle
  :hook (after-init . shackle-mode)
  :custom
  (shackle-default-size 0.4)
  (shackle-rules
   `(
     ("\\*eldoc.*" :align t :select t :regexp t)
     ("\\*compilation.*" :align right :select t :regexp t :size 0.5)
     ;; ("\\*Flymake diagnostics.*" :align t :select t :regexp t)
     ;; TODO: have this handle help window select as well?
     )))

;;------------------------------------------------------------------------------
;; Organization
;;------------------------------------------------------------------------------

(use-package org-journal
  :init
  (setq org-journal-prefix-key "C-c j ") ;; must be set before load

  :custom
  (org-journal-date-format "%A, %d %B %Y")
  (org-journal-file-format "%Y%m%d.org")
  (org-journal-dir (file-name-concat org-directory "journal"))
  ;; (org-journal-dir "~/org/journal/")
  ;; (org-journal-enable-agenda-integration t) ;; this adds FILES
  ;; (org-agenda-files '(org-journal-dir)) ;; this adds a DIR

  :bind
  ("C-c j" . org-journal-new-entry)) ;; TODO: change this? need to be able to open file (even if doesn't) exist

(use-package org-gcal
  :after org-journal

  :preface
  (defun brawndo/get-org-gcal-credential (filepath key)
    (with-temp-buffer
      (insert-file-contents filepath)
      (let* ((data (json-parse-buffer :object-type 'hash-table))
             (root (or (gethash "installed" data)
                       (gethash "web" data))))
        (if root
            (gethash key root)
          (error "Invlid Google credentials format: missing 'installed' or 'web' layer")))))

  :init
  (setq brawndo/org-gcal-secret
        (file-name-concat user-emacs-directory "secrets/org-gcal.json"))

  ;; TODO: add this to preload?
  (require 'plstore)
  (add-to-list 'plstore-encrypt-to "1F51B10269339B9B")
  (setq epg-pinentry-mode 'loopback)

  :custom

  (resize-mini-windows nil) ;; TODO keep this? keeps minibuffer from expanding when we use C-a n

  (org-gcal-client-id
   (brawndo/get-org-gcal-credential brawndo/org-gcal-secret "client_id"))

  (org-gcal-client-secret
   (brawndo/get-org-gcal-credential brawndo/org-gcal-secret "client_secret"))

  (org-gcal-fetch-file-alist '(("brandon.kmetz@gmail.com" . "~/org/gcal.org"))))

(use-package org-agenda
  :ensure nil
  :after org-journal

  :config
  (add-to-list 'org-agenda-files org-directory)
  (add-to-list 'org-agenda-files org-journal-dir)

  ;;:custom
  ;;(org-agenda-files (list org-journal-dir))
  ;;(org-agenda-files (directory-files-recursively "~/org/" "\\.org$")) ;; XXX this adds files, not dirs!

  :preface (defun brawndo/org-agenda-hook () (org-gcal-fetch))
  :hook (org-agenda-mode . brawndo/org-agenda-hook ))

;;------------------------------------------------------------------------------
;; Development
;;------------------------------------------------------------------------------

(use-package flycheck
  :custom
  (global-flycheck-mode nil)
  (flycheck-gcc-language-standard "c++26")
  (flycheck-clang-language-standard "c++26")

  ;; ;; (setq flycheck-highlighting-mode nil)
  ;; (setq-default flycheck-indication-mode 'left-margin)
  ;; :hook(flycheck-mode . flycheck-set-indication-mode)
  )

(use-package treesit-auto
  :preface
  (defun brawndo/upgrade-all-treesit-grammars ()
    "Download and compile the latest versions of all configured Tree-sitter grammars."
    (interactive)
    (when (boundp 'treesit-language-source-alist)
      (dolist (recipe treesit-language-source-alist)
        (let ((lang (car recipe)))
          (message "Upgrading Tree-sitter grammar for %s..." lang)
          (condition-case err
              ;; The second argument 't' skips confirmation prompts
              (treesit-install-language-grammar lang t)
            (error (message "Failed to upgrade %s: %s" lang (error-message-string err))))))
      (message "All Tree-sitter grammars upgraded!")))

  :custom
  (treesit-auto-install 'prompt) ;; t: auto install; 'prompt: ask first; nil: do nothing
  (treesit-font-lock-level 4)

  :mode (("\\.ts\\'" . typescript-ts-mode)
         ("\\.cppm\\'" . c++-ts-mode)
         ("\\.inl\\'" . c++-ts-mode)
         ("\\.tsx\\'" . tsx-ts-mode)
         ("\\.rs\\'" . rust-ts-mode))
  :config
  (treesit-auto-add-to-auto-mode-alist)
  (global-treesit-auto-mode))

(use-package c-ts-mode
  :preface
  (defun brawndo/doxygen-triple-slash ()
    "Add regex pattern to font-lock for triple-slash (///) Doxygen line comments."
    (when (bound-and-true-p c-ts-mode-enable-doxygen)
      (font-lock-add-keywords
       nil
       '(("^\\s-*\\(///.*\\)$" 1 'font-lock-doc-face prepend)))))

  :init
  (setq c-ts-mode-enable-doxygen t)

  :hook
  (c-ts-mode . brawndo/doxygen-triple-slash)
  (c++-ts-mode . brawndo/doxygen-triple-slash))

(use-package evil-nerd-commenter
  :bind ("M-;" . evilnc-comment-or-uncomment-lines))

(use-package forge
  :custom
  (auth-sources '("~/.authinfo"))
  (forge-owned-accounts
   '(("brawndology" . nil)
     ("brawndo" . nil))))

;; FIXME: these require C-x g M a after ghub-post to set the remote since the
;; context is that you have a local repo that isn't (yet) pushed upstream

(use-package ghub
  :config
  (defun brawndo/create-upstream-repo (repo)
    "Create empty repo with name REPO on GitHub"
    (interactive "sEnter repo name: ") ;; TODO: use read-string instead?
    (ghub-post "/user/repos" `((name . ,repo))))

  (defun brawndo/smoopy ()
    "THIS SPACE FOR RENT!"
    (interactive)
    (when-let* ((git-root (locate-dominating-file default-directory ".git"))
               (basename (file-name-nondirectory (directory-file-name git-root))))
      (ghub-post "/user/repos" `((name . ,basename)))

      ;; TODO: maybe check if we have remotes/origin?
      ;; TODO: extract hub:/brawndology from ssh config somehow?
      (magit-remote-add "origin" (concat "hub:/brawndology/" basename ".git"))))
  )


;; NOTE: prelude auto installs hl-todo, maybe put someting in here w/ use-package
;; so LINT and other more useful things can be added WITHOUT using custom.el?

(use-package git-gutter
  :hook (prog-mode . git-gutter-mode ))

(use-package monky ;; magit, but for mercurial
  :custom (monky-process-type 'cmdserver))

(use-package yasnippet-snippets
  :after yasnippet)

(use-package yasnippet
  :diminish yas-minor-mode
  :custom
  (yas-global-mode t)
  ;;(yas-prompt-functions '(yas-ido-prompt)) ;; TODO: what about this? i don't acutally use ido...

  :config
  ;;(add-to-list #'yas-snippet-dirs "snippets")
  (yas-reload-all)

  ;; :bind (:map yas-minor-mode-map
  ;;             ("<tab>" . nil)
  ;;             ("C-'"   . yas-expand))
  )

;; https://stackoverflow.com/questions/62624352/can-i-use-gcc-compiler-and-clangd-language-server
;; https://ianyepan.github.io/posts/emacs-ide/
;; https://taingram.org/blog/emacs-lsp-ide.html

(use-package prelude-custom
  :ensure nil
  :custom (prelude-lsp-client 'lsp-mode))

(use-package lsp-mode
  :init

  (setq lsp-format-buffer-on-save t)

  ;; (setq lsp-log-io t)
  (setq lsp-clients-clangd-args '("--background-index"
                                  "--clang-tidy"
                                  "--experimental-modules-support"
                                  ;; "--completion-style=detailed"
                                  ;; "--parse-forwarding-functions"
                                  ;; "--fallback-style=Google"
                                  "--pretty"
                                  "--log=verbose"
                                  "--log=info"
                                  "--pch-storage=memory"
                                  "--header-insertion=never"
                                  ))

  ;; FIXME TIL that this must EXACTLY match the compiler in the json database...need dir local stuff or something
  ;; XXX ALSO symlinks DON'T work
  (when (eq system-type 'gnu/linux)
    ;; (add-to-list 'lsp-clients-clangd-args "--query-driver=/usr/bin/c++")
    ;; (add-to-list 'lsp-clients-clangd-args "--query-driver=/home/brawndo/toolchains/gcc-17/bin/g++")
    (add-to-list 'lsp-clients-clangd-args "--query-driver=/usr/bin/g++-16")
    )

  (when (eq system-type 'darwin)
    ;; TODO: these don't seem to exist anymore
    (setq lsp-clients-clangd-executable "/opt/local/libexec/llvm-17/bin/clangd")
    (setq lsp-clients-clangd-library-directories '("/usr/" "/opt/custom/gcc-devel/"))

    (add-to-list 'lsp-clients-clangd-args "--query-driver=/opt/custom/gcc-devel/bin/g++"))


  :hook (((c-mode c++-mode emacs-lisp-mode) . lsp-deferred)
         (lsp-mode . lsp-enable-which-key-integration))

  :commands lsp lsp-deferred)

(use-package helm-lsp
  :commands helm-lsp-workspace-symbol)

(use-package lsp-ui
  :bind (:map lsp-ui-mode-map
              ("C-c C-l w" . helm-lsp-workspace-symbol)
              ("C-c C-l g" . lsp-find-definition))
  :custom
  (lsp-ui-doc-enable nil)
  (lsp-ui-doc-header t)
  (lsp-ui-doc-include-signature t)
  (lsp-ui-doc-border (face-foreground 'default))
  (lsp-ui-sideline-show-code-actions t)
  (lsp-ui-sideline-delay 0.05)

  (lsp-ui-sideline-enable t)
  (lsp-ui-sideline-update-mode 'line)
  (lsp-ui-sideline-show-code-actions t)
  (lsp-ui-sideline-show-hover t)
  (lsp-ui-sideline-ignore-duplicate t)
  (lsp-ui-sideline-show-code-actions t)
  (lsp-ui-sideline-delay 0.05)
  (lsp-ui-doc-enable t)
  (lsp-ui-doc-border (face-foreground 'default))
  (lsp-ui-doc-header t)
  (lsp-ui-doc-include-signature t)
  (lsp-ui-doc-position 'at-point)
  (lsp-ui-imenu-enable t)
  (lsp-eldoc-enable-hover nil))

;; (use-package lsp-sonarlint
;;   :custom

;;   (lsp-sonarlint-auto-download t)
;;   (lsp-sonarlint-download-url
;;    (cond
;;     ((eq system-type 'gnu/linux)
;;      "https://github.com/SonarSource/sonarlint-vscode/releases/download/5.2.3%2B80233/sonarlint-vscode-linux-x64-5.2.3.vsix")

;;     ((eq system-type 'darwin)
;;      "https://github.com/SonarSource/sonarlint-vscode/releases/download/5.2.1%2B80172/sonarlint-vscode-darwin-x64-5.2.1.vsix")
;;     ))

;;   ;; (lsp-sonarlint-download-url
;;   ;;  (concat
;;   ;;   "https://github.com/SonarSource/sonarlint-vscode/releases/download/5.2.3%2B80233/"
;;   ;;   (cond
;;   ;;    ((eq system-type 'gnu/linux)
;;   ;;     "sonarlint-vscode-linux-x64-5.2.3.vsix")

;;   ;;    ((eq system-type 'darwin)
;;   ;;     "/sonarlint-vscode-darwin-x64-5.2.1.vsix")
;;   ;;    ))
;;   ;;  )

;;   ;;(lsp-sonarlint-use-system-jre t)
;;   (lsp-sonarlint-enabled-analyzers '("java"))
;;   (lsp-sonarlint-cfamily-compile-commands-path "${workspaceFolder}/build/compile_commands.json")

;;   (lsp-sonarlint-show-analyzer-logs t)
;;   (lsp-sonarlint-verbose-logs t)
;;   )

;; NOTE(BK): install buildifer w/ go, put ~/go/bin on path and you're done
(use-package bazel
  :custom (bazel-buildifier-before-save t)
  :config (add-to-list 'auto-mode-alist '("\\.\\(BUILD\\)\\'" . bazel-mode)))

;; NOTE(BK): this provides a bit more featureful experience than projectile
;; NOTE(BK): this also SEEMS to be confused by conan 2 monorepos, but that's okay
;; bc that feature is bleeding edge and can probably be ignored (for now...)
(use-package cmake-integration
  :vc (:url "https://github.com/darcamo/cmake-integration.git" :rev :newest)
  :bind ("C-c m" . cmake-integration-transient))

;;------------------------------------------------------------------------------
;; Cruft
;;------------------------------------------------------------------------------

;; (use-package flymake
;;   :init (setq flymake-margin-indicator-position 'right-margin))

;; (use-package eglot
;;   :init
;;   ;;(setq eldoc-echo-area-use-multiline-p nil)
;;   :config
;;   (add-to-list 'eglot-server-programs
;;                ;; TODO: and semgrep..semgrep is installed locally

;;                '((c--ts-mode c++-ts-mode)
;;                  . ("clangd"
;;                     "--background-index"
;;                     "-query-driver=/usr/bin/c++"
;;                     "--clang-tidy"
;;                     "--pretty"
;;                     "--completion-style=detailed"))))

;; (use-package sideline-eglot
;;   :hook (eglot-mode . sideline-mode))

;; (use-package sideline-flymake
;;   :custom
;;   (sideline-flymake-display-mode 'line)
;;   :hook (flymake-mode . sideline-mode))

;; (use-package sideline
;;   :custom
;;   (sideline-backends-right '(sideline-eglot
;;                              ;;sideline-flymake
;;                              )))



;; TODO see if this will ever work..does something weird with M-BKSPC....

;; (use-package kkp
;;   :hook (tty-setup . global-kkp-mode)
;;   :config
;;   ;; (setq kkp-alt-modifier 'alt) ;; use this if you want to map the Alt keyboard modifier to Alt in Emacs (and not to Meta)

;;   ;; For C-g aborting blocking subprocesses, see "C-g and blocking
;;   ;; subprocesses" in the README.
;;   ;; (setq kkp-restore-legacy-keys-around-subprocesses t)
;;   )


;; (use-package gcmh
;;   :hook (after-init . gcmh-mode)) ;; for startup performance




;; (defun my/cpp-jump-to-module-or-definition ()
;;   "Jump to `export module <name>;` if point is on an `import` line, else normal go-to-definition."
;;   (interactive)
;;   (let ((line (thing-at-point 'line t)))
;;     (if (and line
;;              (string-match "^[ \t]*\\(?:export[ \t]+\\)?import[ \t]+\\([a-zA-Z0-9_.:]+\\)[ \t]*;" line))
;;         (let* ((mod-name (match-string 1 line))
;;                (root (expand-file-name
;;                       (or (locate-dominating-file default-directory ".dir-locals.el")
;;                           (locate-dominating-file default-directory ".git")
;;                           default-directory)))
;;                (files (directory-files-recursively
;;                        root "\\.\\(cppm\\|ixx\\|mpp\\|mxx\\|cc\\|cpp\\|hpp\\)$"))
;;                (regexp (format "^[ \t]*export[ \t]+module[ \t]+%s[ \t]*;"
;;                                (regexp-quote mod-name)))
;;                (target nil))
;;           (catch 'done
;;             (dolist (file files)
;;               (unless (string-match-p "/build/" file)
;;                 (with-temp-buffer
;;                   (insert-file-contents file)
;;                   (goto-char (point-min))
;;                   (when (re-search-forward regexp nil t)
;;                     (setq target (cons file (line-number-at-pos)))
;;                     (throw 'done t))))))
;;           (if target
;;               (progn
;;                 (xref-push-marker-stack)
;;                 (find-file (car target))
;;                 (goto-char (point-min))
;;                 (forward-line (1- (cdr target))))
;;             (message "Could not find 'export module %s;' in %s" mod-name root)))
;;       (call-interactively #'xref-find-definitions))))

;; (with-eval-after-load 'lsp-mode
;;   (define-key lsp-mode-map [remap xref-find-definitions] #'my/cpp-jump-to-module-or-definition)
;;   (define-key lsp-mode-map [remap lsp-find-definition] #'my/cpp-jump-to-module-or-definition))


;; (defun my/cpp-jump-to-module-or-definition ()
;;   "Jump to `export module <name>;` if point is on an `import` line, else normal go-to-definition."
;;   (interactive)
;;   (let ((line (thing-at-point 'line t)))
;;     (if (and line
;;              (string-match "^[ \t]*\\(?:export[ \t]+\\)?import[ \t]+\\([a-zA-Z0-9_.:]+\\)[ \t]*;" line))
;;         (let* ((mod-name (match-string 1 line))
;;                (root (expand-file-name
;;                       (or (locate-dominating-file default-directory ".dir-locals.el")
;;                           (locate-dominating-file default-directory ".git")
;;                           default-directory)))
;;                (project-files (directory-files-recursively
;;                                root "\\.\\(cppm\\|ixx\\|mpp\\|mxx\\|cc\\|cpp\\|hpp\\)$"))
;;                (std-files (when (file-directory-p "/usr/include/c++/16/bits")
;;                             (directory-files "/usr/include/c++/16/bits" t "^std\\..*\\.cc$")))
;;                (files (append project-files std-files))
;;                (regexp (format "^[ \t]*export[ \t]+module[ \t]+%s[ \t]*;"
;;                                (regexp-quote mod-name)))
;;                (target nil))
;;           (catch 'done
;;             (dolist (file files)
;;               (unless (string-match-p "/build/" file)
;;                 (with-temp-buffer
;;                   (insert-file-contents file)
;;                   (goto-char (point-min))
;;                   (when (re-search-forward regexp nil t)
;;                     (setq target (cons file (line-number-at-pos)))
;;                     (throw 'done t))))))
;;           (if target
;;               (progn
;;                 (xref-push-marker-stack)
;;                 (find-file (car target))
;;                 (goto-char (point-min))
;;                 (forward-line (1- (cdr target))))
;;             (message "Could not find 'export module %s;'" mod-name)))
;;       (call-interactively #'xref-find-definitions))))




;; (defun my/cpp-jump-to-module-or-definition ()
;;   "Jump to `export module <name>;` if point is on an `import` line, else normal go-to-definition."
;;   (interactive)
;;   (let ((line (thing-at-point 'line t)))
;;     (if (and line
;;              (string-match "^[ \t]*\\(?:export[ \t]+\\)?import[ \t]+\\([a-zA-Z0-9_.:]+\\)[ \t]*;" line))
;;         (let* ((mod-name (match-string 1 line))
;;                (root (expand-file-name
;;                       (or (locate-dominating-file default-directory ".dir-locals.el")
;;                           (locate-dominating-file default-directory ".git")
;;                           default-directory)))
;;                (project-files (directory-files-recursively
;;                                root "\\.\\(cppm\\|ixx\\|mpp\\|mxx\\|cc\\|cpp\\|hpp\\)$"))
;;                (std-files (when (file-directory-p "/usr/include/c++/16/bits")
;;                             (directory-files "/usr/include/c++/16/bits" t "^std\\(?:\\..*\\)?\\.cc$")))
;;                (files (append project-files std-files))
;;                (regexp (format "^[ \t]*export[ \t]+module[ \t]+%s[ \t]*;"
;;                                (regexp-quote mod-name)))
;;                (target nil))
;;           (catch 'done
;;             (dolist (file files)
;;               (unless (string-match-p "/build/" file)
;;                 (with-temp-buffer
;;                   (insert-file-contents file)
;;                   (goto-char (point-min))
;;                   (when (re-search-forward regexp nil t)
;;                     (setq target (cons file (line-number-at-pos)))
;;                     (throw 'done t))))))
;;           (if target
;;               (progn
;;                 (xref-push-marker-stack)
;;                 (find-file (car target))
;;                 (goto-char (point-min))
;;                 (forward-line (1- (cdr target))))
;;             (message "Could not find 'export module %s;'" mod-name)))
;;       (call-interactively #'xref-find-definitions))))


;; (defun my/cpp-jump-to-module-or-definition ()
;;   "Jump to `export module <name>;` from `import <name>;` or `module <name>;`, else normal go-to-definition."
;;   (interactive)
;;   (let ((line (thing-at-point 'line t)))
;;     (if (and line
;;              (string-match "^[ \t]*\\(?:\\(?:export[ \t]+\\)?import\\|module\\)[ \t]+\\([a-zA-Z0-9_.:]+\\)[ \t]*;" line))
;;         (let* ((mod-name (match-string 1 line))
;;                (root (expand-file-name
;;                       (or (locate-dominating-file default-directory ".dir-locals.el")
;;                           (locate-dominating-file default-directory ".git")
;;                           default-directory)))
;;                (project-files (directory-files-recursively
;;                                root "\\.\\(cppm\\|ixx\\|mpp\\|mxx\\|cc\\|cpp\\|hpp\\)$"))
;;                (std-files (when (file-directory-p "/usr/include/c++/16/bits")
;;                             (directory-files "/usr/include/c++/16/bits" t "^std\\(?:\\..*\\)?\\.cc$")))
;;                (files (append project-files std-files))
;;                (regexp (format "^[ \t]*export[ \t]+module[ \t]+%s[ \t]*;"
;;                                (regexp-quote mod-name)))
;;                (target nil))
;;           (catch 'done
;;             (dolist (file files)
;;               (unless (string-match-p "/build/" file)
;;                 (with-temp-buffer
;;                   (insert-file-contents file)
;;                   (goto-char (point-min))
;;                   (when (re-search-forward regexp nil t)
;;                     (setq target (cons file (line-number-at-pos)))
;;                     (throw 'done t))))))
;;           (if target
;;               (progn
;;                 (xref-push-marker-stack)
;;                 (find-file (car target))
;;                 (goto-char (point-min))
;;                 (forward-line (1- (cdr target))))
;;             (message "Could not find 'export module %s;'" mod-name)))
;;       (call-interactively #'xref-find-definitions))))





(defun my/cpp--find-std-module-files (root)
  "Find `std.cc` / `std.compat.cc` dynamically from `compile_commands.json` or system C++ dirs."
  (let* ((candidates (mapcar (lambda (sub) (expand-file-name sub root))
                             '("build/Release" "build/Debug" "build" ".")))
         (existing (seq-filter (lambda (dir)
                                 (file-exists-p (expand-file-name "compile_commands.json" dir)))
                               candidates))
         (sorted (sort existing
                       (lambda (a b)
                         (file-newer-than-file-p
                          (expand-file-name "compile_commands.json" a)
                          (expand-file-name "compile_commands.json" b)))))
         (cc-file (when sorted
                    (expand-file-name "compile_commands.json" (car sorted))))
         (found nil))
    (when cc-file
      (with-temp-buffer
        (insert-file-contents cc-file)
        (goto-char (point-min))
        (while (re-search-forward "\"file\"[ \t]*:[ \t]*\"\\([^\"]+/bits/std\\(?:\\.compat\\)?\\.cc\\)\"" nil t)
          (let ((path (match-string 1)))
            (when (file-exists-p path)
              (push path found))))))
    (or (nreverse found)
        ;; Fallback if compile_commands.json doesn't list std.cc: check newest GCC version dir
        (let ((bits-dirs (sort (append (file-expand-wildcards "/usr/local/include/c++/*/bits")
                                       (file-expand-wildcards "/usr/include/c++/*/bits"))
                               #'string>)))
          (when bits-dirs
            (directory-files (car bits-dirs) t "^std\\(?:\\..*\\)?\\.cc$"))))))

(defun my/cpp-jump-to-module-or-definition ()
  "Jump to `export module <name>;` from `import <name>;` or `module <name>;`, else normal go-to-definition."
  (interactive)
  (let ((line (thing-at-point 'line t)))
    (if (and line
             (string-match "^[ \t]*\\(?:\\(?:export[ \t]+\\)?import\\|module\\)[ \t]+\\([a-zA-Z0-9_.:]+\\)[ \t]*;" line))
        (let* ((mod-name (match-string 1 line))
               (root (expand-file-name
                      (or (locate-dominating-file default-directory ".dir-locals.el")
                          (locate-dominating-file default-directory ".git")
                          default-directory)))
               (project-files (directory-files-recursively
                               root "\\.\\(cppm\\|ixx\\|mpp\\|mxx\\|cc\\|cpp\\|hpp\\)$"))
               (std-files (my/cpp--find-std-module-files root))
               (files (append project-files std-files))
               (regexp (format "^[ \t]*export[ \t]+module[ \t]+%s[ \t]*;"
                               (regexp-quote mod-name)))
               (target nil))
          (catch 'done
            (dolist (file files)
              (unless (string-match-p "/build/" file)
                (with-temp-buffer
                  (insert-file-contents file)
                  (goto-char (point-min))
                  (when (re-search-forward regexp nil t)
                    (setq target (cons file (line-number-at-pos)))
                    (throw 'done t))))))
          (if target
              (progn
                (xref-push-marker-stack)
                (find-file (car target))
                (goto-char (point-min))
                (forward-line (1- (cdr target))))
            (message "Could not find 'export module %s;'" mod-name)))
      (call-interactively #'xref-find-definitions))))


(with-eval-after-load 'lsp-mode
  (define-key lsp-mode-map [remap xref-find-definitions] #'my/cpp-jump-to-module-or-definition)
  (define-key lsp-mode-map [remap lsp-find-definition] #'my/cpp-jump-to-module-or-definition))
