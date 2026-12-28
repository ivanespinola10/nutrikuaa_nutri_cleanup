# Nutrikuaa Nutri 1.0 — Release Readiness

Nutrikuaa Nutri 1.0 is feature-frozen.

## Gate 1 — RC cleanup
- One visible version: RC · 1.0.0.
- UTF-8/mojibake cleanup.
- Internal assistant markers hidden and no longer written.
- USDA ranking: Foundation, then SR Legacy, then FNDDS.
- Nutri IA excludes fast-food-like/prepared matches as default building blocks.
- Energy is normalized again after protein boosting.
- Extreme energy/macronutrient deviations block applying a draft.
- Imported/professional Spanish and Portuguese foods can be found from the
  assistant's English search terms.
- Patient-facing USDA names use curated translations only.
- V1 commercial target: installable Web/PWA on Chrome and Edge. Native Windows builds are not release gates.
- Firebase CLI cache is ignored.

## Gate 2 — before real clinical data
- Definitive patient deletion with related local records: implemented in RC1.
- Commercial privacy/terms dialog: implemented as product draft; legal review by market remains.
- Firebase/tester runtime removed from the commercial release branch.
- Protect the active browser database at rest with user-controlled key handling: integrated candidate verified with synthetic patient data in Chromium; real clinical use remains blocked until all gates pass.
- Test encrypted backup/restore in a clean browser profile: passed with an independent browser context and synthetic data in CI 50562041497. Repeat in each release candidate.
- Verify persistent storage request and explicit data-clearing warning: pending. Multi-tab denial and offline encrypted recovery have passed synthetic CI.
- Offline PDF generation, preview bytes and download passed Chromium CI. Visual review in Chrome and Edge and enforced CSP remain pending.
- Review runtime network traffic and dependencies: pending.

## Gate 3 — before payment
- Production build without tester/Firebase gate.
- Dodo Payments activation/validation/deactivation in test mode.
- Secure local license state.
- Normal offline use after activation.

## Gate 4 — release
- Web/PWA only; no native installer or signing requirement.
- Verify installability, cold offline navigation and offline catalog, plus functional restart with fictitious patient data.
- Dodo Payments Test Mode E2E.
- Offline restart, PDF, backup and restore.
- Tag v1.0.0.

## Clinical web encryption decision gate

The pre-vault baseline used sqflite_common_ffi_web 1.0.2 / sqlite3 2.9.4 / Dart 3.10.8. The isolated CI probe uses Dart 3.12.2, sqflite_common_ffi_web 1.3.2 and sqlite3 3.9.3 with sqlite3mc. The probe does not use or migrate actual app data. Encryption support is experimental: it must demonstrate correct-key reopen, rejection of wrong keys, ciphertext rather than a plaintext SQLite header or fixture, and coexistence with an unencrypted public catalog. A passing probe alone does not authorize real patient use. Subsequent product work must implement a user-held password, fail closed, verify migration/rollback, avoid a plaintext fallback, protect storage from multi-tab conflicts, and verify backups, offline unlock, CSP and recovery. Keep clinicalStorageEncrypted false until full acceptance.

## Integrated vault candidate

The candidate CI uses Flutter 3.50.3 and the pinned SQLite library versions proven by the independent cipher test. Flutter 3.44.2 could not resolve sqlite3 3.9.3 because it pinned meta 1.18.0; Flutter 3.50.3 resolves meta 1.19.0 without overrides. CI run 50529783353 passed dependency resolution, analysis, Flutter tests, SQLite web preparation, release web compilation and offline cache generation; the resolved lock is committed and CI checks it for drift. The Chromium smoke reached the password form but timed out before the local access gate; full browser acceptance remains open. The subsequent CI build enables safe stage logging for synthetic QA only. Do not enable it in a commercial release. The private database has a new encrypted path; the public USDA catalog continues using standard SQLite. The startup gate requires a local password and a Web Lock; no account, key persistence, or plaintext fallback. Existing legacy database files are not modified. Export a verified encrypted backup from the prior build and restore into the new vault before migrating an installation. Retention/removal of legacy files, password loss recovery, full browser QA, lock behavior and actual encrypted patient persistence remain acceptance gates. Do not set clinicalStorageEncrypted true until those gates pass. Native distribution remains unsupported.


### Persistent web connection repair

CI 50530535805 passed 69 Flutter tests and produced the offline web build, but the browser failed before SQLite onConfigure. The pinned web factory explicitly rejects persistent multi-connection opens. Use one connection (`singleInstance: true`), acquire the Web Lock before even inspecting the private IndexedDB storage, and isolate the clinical connection in a per-document dedicated Worker instead of sharing an unlocked database across tabs. The pinned package marks the Worker selector testing-only; treat it as a compatibility dependency and test on every SDK/package upgrade. The same encrypted path and storage are retained; no data is deleted or migrated. The authentication callback must execute on every new clinical open; exceptions in the key callback are sanitized. CI must prove the competing tab is denied and wrong-key/correct-key offline reopen works before this gate is closed.


### Proven browser gate and next acceptance step

CI 50531667487 / commit 500923d completed successfully. It passed all 69 Flutter tests, generated the 47-asset offline build, initialized the actual encrypted schema in the app, denied a competing tab, rejected a wrong local key in onConfigure and accepted the right key after reopening fully offline. The independent ciphertext proof also passed. This is a validated startup milestone, not clinical approval: the next smoke extension creates a synthetic patient through the app offline, closes and reopens the page, verifies the record is visible again, and checks the actual persisted IndexedDB blocks for an unencrypted header or synthetic marker. Backup/restore, PDF, CSP enforcement, recovery and release criteria are still pending. Keep clinicalStorageEncrypted false.


### Durable local storage redesign (RC only)

CI 50532349808 failed on incomplete automated password entry. Its parallel PR run 50532356659 reached the patient workflow, created a synthetic patient offline, and then found an empty patient list after reopening. This is an actual durability blocker, not a passing browser gate. The IndexedDB VFS queues asynchronous writes and its SQLite xSync does not wait for IndexedDB persistence. Switch the active clinical vault to the pinned package's OPFS backend (synchronous file handles in a dedicated worker), require rollback journal DELETE and synchronous FULL, and reject browsers where OPFS is unavailable. Do not fall back to IndexedDB. The public USDA catalog remains on its original backend. Existing IndexedDB RC vaults and the plaintext beta DB are detected by name and left untouched. The RC is not deployed for real patient use; migrate prior RC/legacy test records only by verified encrypted backup and restore, not by clearing storage or copying live files. The old QA diagnostics remain synthetic-only. The extended test inspects the actual OPFS file while locked, then must recover the same patient after closing and reopening offline. Neither encryption nor durability is released until this succeeds, followed by backup/restore, PDF, browser persistence, CSP and recovery acceptance.


### OPFS smoke result and keyboard retry

Both runs 50560248143 and 50560251628 successfully built the OPFS candidate, passed the independent cipher probe, created the actual OPFS schema, and blocked a second tab. Both stopped at the offline wrong-password form: the DOM input reported the expected synthetic value but the Dart controller rejected its input length. No authentication or patient persistence result can be claimed from these runs. Replace DOM fill with sequential real keyboard events and verify the input before submission, fail early on input-format rejection, and retain the mandatory wrong-key SQLite authentication, ciphertext and same-patient offline reopen assertions. The product's password rules and encryption gates are unchanged.


### Verified encrypted patient persistence; backup acceptance next

Push CI 50560827465 (commit 38de24b) completed successfully. The actual app created a synthetic patient with network disabled, verified that the OPFS file had neither a plaintext SQLite header nor the synthetic patient marker, authenticated the correct local key, and recovered the same patient after a full page close/reopen while offline. The competing tab block and rejected wrong-key SQLite authentication also passed. The independent cipher probe and Flutter tests passed. This confirms the durability milestone for the tested Chromium environment, not production clinical approval; no prior database is removed or automatically migrated.

Extend that same mandatory browser gate to download an actual encrypted .nutrikuaa file offline, independently authenticate its PBKDF2/AES-GCM envelope using Node crypto, inspect the expected synthetic patient without logging the decrypted payload, and import the downloaded bytes into a separate browser context with its own local password. The recovery context must show no patients before seeding a synthetic sentinel. A wrong backup password must reject without modifying that sentinel; the correct password requires explicit replacement confirmation, restores the original patient, and the patient must persist across an offline restart with an encrypted OPFS file. No runtime external requests may occur. The test uses synthetic records exclusively. Keep clinicalStorageEncrypted false until backup, offline PDF, persistence/recovery UX, enforced CSP, dependency/network review and the remaining release gates pass. The current extension is not considered proven until both the actual export and import assertions complete in CI.


### Verified encrypted export; restore error UX repair

Runs 50561332684 and 50561336047 repeated the offline patient persistence proof and independently authenticated the actual downloaded encrypted backup, including its only expected synthetic patient. Both created an independent vault and reached wrong-password import. Failure screenshots show “Incorrect password or corrupted backup” rendered by the app; the locator timed out because SelectableText exposed that message as a disabled textbox rather than accessible text. Restore confirmation and restart assertions did not run. Replace raw backup exceptions with localized, generic messages, expose errors as accessible live-region text, and hold the busy guard throughout backup/export and import/confirmation. Only report unchanged data before a restore starts. New export always encrypts. Keep the wrong-password rejection, sentinel protection, correct-password restoration, actual ciphertext and offline restart assertions mandatory. No production deployment or real clinical data authorization.


### Verified encrypted recovery; offline PDF gate

Push CI 50562041497 (commit 8bf6c50) completed successfully: all 69 Flutter tests, the independent cipher proof, the actual app offline patient persistence, independently authenticated encrypted export, wrong backup password rejected without replacing an existing synthetic record, and correct-password restore into a distinct vault with the recovered patient visible and encrypted after offline restart. The prior beta remains unchanged. Keep clinicalStorageEncrypted false pending all remaining acceptance gates.

The web PDF candidate preserves the existing PDF generation service and native development preview, but uses a same-origin Blob URL and the browser's built-in PDF viewer instead of downloading PDF.js at runtime. The user can explicitly download the same bytes even when inline viewing is disabled. The UI warns that the exported PDF itself is not encrypted. The preview object URL is revoked when changed or disposed; do not cache the PDF in application storage or transmit it. The existing resolved package:web dependency is directly pinned with no version change. Verify the actual web app in a separate full Chromium browser context using synthetic records: create a plan from the bundled catalog offline, preserve/acknowledge the incomplete-plan warning, check the same-origin preview Blob MIME/signature, compare the downloaded bytes by SHA-256 and independently extract expected synthetic patient, food, quantity and free-edition attribution, then check that preview invalidation revokes the Blob URL. No runtime external requests. The PDF check is not a substitute for visual acceptance in normal Chrome and Edge, CSP enforcement, persistence/recovery UX, dependency/network review or real-mode commercial acceptance. Do not deploy or enable real patient records or live payments.


### Independent browser smoke reporting

PR run 50569388833 passed Flutter analysis/tests, web compilation, the independent cipher probe, actual OPFS ciphertext and offline recovery, and rejection of the wrong backup key. The correct-key restore reported success, but Flutter exposed the same snackbar in both the accessibility tree and its live announcement; Playwright strict mode stopped before testing the reopened recovery vault or PDF. Match the exact success text without requiring a unique duplicate announcement; retain all subsequent patient, sentinel, ciphertext and offline restart assertions. Run both backup and PDF smokes even when one fails and require both exit codes to be zero for CI success. This is a test reliability change, not a relaxation of release gates.

Push run 50569385060 repeated and fully passed the encrypted backup/restore smoke. Full Chromium also reported inline PDF support, unlocked a fresh vault offline, created the synthetic PDF patient and created an empty weekly plan. It stopped before selecting a food because Flutter exposed the summary as a group named “Resumen semanal Días planificados: 0 de 7”, not a separate text node. Match the actual accessible group at both zero and one planned day, and require the USDA source checkbox to become checked. The test has not yet generated or validated a PDF. The feature remains a private candidate until both browser gates pass.

### Offline PDF and public catalog verified

Runs 50572076035 and 50572081886 passed on the single-connection web catalog installer. Both checked offline USDA search, synthetic weekly plan, PDF preview and matching download, independent content extraction, free attribution, Blob revocation and encrypted restore. Visual review in normal Chrome and Edge profiles remains outstanding.

The vault screen checks persistence on entry. Only the explicit button requests permission. Clearing site data or deleting the profile can still remove local records. Keep a separate encrypted backup. Test granted, denied, unavailable and blocked APIs, the data-loss warning and status before unlocking. Keep real clinical use and live payments disabled pending release acceptance.

### Commercial client dependencies and private policy checks

CI runs 50671657707 and 50671663752 passed all seven browser navigations per run with the hosting policy enforced privately. Hosting remains report-only. The offline scenarios detected no external HTTP requests. The test runner checks readiness without unsafe-eval. The licensing client sends action, license key and installation ID to the configured service. Checkout opens separately. Neither payment nor activation was exercised by those runs.

The commercial Flutter client drops Firebase Core, Auth and Firestore. Historical tester sources are preserved as text under docs/legacy-beta. Use feature/public-beta-freemium for the original tester workflow. The licensing backend under functions still uses Firebase Admin and Firestore. This change performs no deployment or migration.

### Nutri RC4 — 2026-12-27 pilot results

The operator confirmed LIVE activation, revalidation and deactivation directly with Dodo and via Firebase. The isolated web pilot on port 18766 activated Premium, reopened offline and was reported validated and deactivated. This used a manually imported key. No paid order or automatic fulfillment was verified.

The public demo worker ID starts with 513b0899a753. All 49 asset hashes matched. A local replay of these files in Chromium under the Hosting CSP tested persistent storage with simulated grant, denial, unavailable API and rejected API calls. The UI requested permission only on user action and showed a warning when persistence could not be confirmed. This does not establish retention on every device.

The public license mode defaults to false. It requires NUTRI_PUBLIC_LICENSES=true, NUTRI_ALLOW_LIVE_DODO=true, NUTRI_LICENSE_PILOT=off, the configured Nutri LIVE product and the canonical browser origin https://nutri.nutrikuaa.com. Origin checks are browser restrictions only. The provider and signed per-installation entitlement validate access. Keep this mode off until release acceptance. Never publish an expiring pilot as the commercial backend. Disable both imported pilot keys in Dodo before launch, especially the predictable first key. Revoke neither a customer license nor the product entitlement.

Still verify automatic delivery for the LIVE product, product terms and regional catalog rights, visual PDF output in Chrome and Edge, and encrypted backup recovery on the target release before clinical release. Keep synthetic data warnings and the clinical gate until accepted.
