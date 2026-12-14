## 0.12.3

 - **FIX**(apple): resolve one Firebase iOS SDK version from firebase_core ([#18987](https://github.com/firebase/flutterfire/issues/18987)). ([3110f179](https://github.com/firebase/flutterfire/commit/3110f1799a1820aa3f2653e443e8a550a4685919))
 - **FEAT**(core): bump Firebase iOS SDK to 13.3.0 ([#19062](https://github.com/firebase/flutterfire/issues/19062)). ([b00891fe](https://github.com/firebase/flutterfire/commit/b00891fedc5ad57317e0a81407069d7865501690))

## 0.12.2

 - **FIX**: pass analyze and format on Flutter 3.50 ([#18950](https://github.com/firebase/flutterfire/issues/18950)). ([e5339880](https://github.com/firebase/flutterfire/commit/e53398808f6d78b293d4ac1455f296b9257a096d))
 - **FEAT**(android): detect built-in Kotlin instead of checking the AGP version ([#18355](https://github.com/firebase/flutterfire/issues/18355)). ([4376b824](https://github.com/firebase/flutterfire/commit/4376b824405005092630aef97a5b7f31a394aaa7))
 - **FEAT**(android): migrate plugins to built-in Kotlin on Flutter 3.44 ([#18922](https://github.com/firebase/flutterfire/issues/18922)). ([1abe0561](https://github.com/firebase/flutterfire/commit/1abe05614d03f22782f597f847c1fc9c8c57f016))

## 0.12.1

 - **FIX**(android): replace Groovy space-assignment in plugin build.gradle files ([#18837](https://github.com/firebase/flutterfire/issues/18837)). ([09e913ac](https://github.com/firebase/flutterfire/commit/09e913acd98fa25ea6ff547141e7caf421b7b02d))

## 0.12.0

> Note: This release has breaking changes.

 - **FIX**(android): build on Firebase BoM 35 and require minSdk 24 ([#18782](https://github.com/firebase/flutterfire/issues/18782)). ([7555707d](https://github.com/firebase/flutterfire/commit/7555707dec23382dfce1e7841c00446a21c9a406))
 - **BREAKING** **FEAT**: bump Firebase iOS SDK to 13.0.0 ([#18771](https://github.com/firebase/flutterfire/issues/18771)). ([dbf7f754](https://github.com/firebase/flutterfire/commit/dbf7f7543a37386f7e8e314d8344be82b0483b77))

## 0.11.6

 - **FEAT**(core): bump Firebase iOS SDK to 12.19.0 ([#18683](https://github.com/firebase/flutterfire/issues/18683)). ([35e39637](https://github.com/firebase/flutterfire/commit/35e39637f4cbef0d70043047f80d6f6e80daf8fe))

## 0.11.5

 - **REFACTOR**(core,apple): migrate iOS/macOS plugin implementation to Swift ([#18569](https://github.com/firebase/flutterfire/issues/18569)). ([3b9a655b](https://github.com/firebase/flutterfire/commit/3b9a655b8ac8ac5f6efa23ea63e210b597f2ec02))
 - **FIX**(ci): bump Kotlin Gradle plugin to 2.3.0 ([#18600](https://github.com/firebase/flutterfire/issues/18600)). ([4c3865e2](https://github.com/firebase/flutterfire/commit/4c3865e2e56bf59904a9f48a6e70f0f963df2cda))
 - **FIX**(ci): align Android toolchain and analyzer with Flutter 3.47 ([#18566](https://github.com/firebase/flutterfire/issues/18566)). ([87ace849](https://github.com/firebase/flutterfire/commit/87ace8496fec75c461f3b29a9b8a85d46e286957))
 - **FIX**(android): remove plugin-local AGP and Kotlin Gradle Plugin pins from buildscript blocks ([#18139](https://github.com/firebase/flutterfire/issues/18139)). ([4f6960c4](https://github.com/firebase/flutterfire/commit/4f6960c437da6945e2db2505f4e0a92fef5b76da))
 - **FEAT**: bump Firebase iOS SDK to 12.18.0 ([#18596](https://github.com/firebase/flutterfire/issues/18596)). ([07febc37](https://github.com/firebase/flutterfire/commit/07febc37617ab8b4f6f06e7208baa6a15ce2ef70))

## 0.11.4+6

 - **FIX**(app_check): sync SPM pins to 12.17.0 and fix Windows Activate override after [#18505](https://github.com/firebase/flutterfire/issues/18505) ([#18515](https://github.com/firebase/flutterfire/issues/18515)). ([ce1f6e05](https://github.com/firebase/flutterfire/commit/ce1f6e05e2d2645c414f8e731d3d082436caa012))

## 0.11.4+5

 - Update a dependency to the latest release.

## 0.11.4+4

 - Update a dependency to the latest release.

## 0.11.4+3

 - Update a dependency to the latest release.

## 0.11.4+2

 - Update a dependency to the latest release.

## 0.11.4+1

 - Update a dependency to the latest release.

## 0.11.4

 - **REFACTOR**: move all packages to workspace ([#18182](https://github.com/firebase/flutterfire/issues/18182)). ([6cdfcb10](https://github.com/firebase/flutterfire/commit/6cdfcb103da7be46ccb190d7e107d8c537aa1ff8))
 - **FEAT**: upgrade pigeon to version 26.3.4 ([#18205](https://github.com/firebase/flutterfire/issues/18205)). ([cb6b4aef](https://github.com/firebase/flutterfire/commit/cb6b4aeffc568755ea3eebe32b998f00237bf5ad))

## 0.11.3

 - **FEAT**: use local firebase_core instead of remote SPM dependency ([#18141](https://github.com/firebase/flutterfire/issues/18141)). ([995caf40](https://github.com/firebase/flutterfire/commit/995caf400df80c0fde7151c651ccc6c0f756e381))

## 0.11.2

 - **FIX**(android): remove kotlin-android since AGP 9 supports it ([#18059](https://github.com/firebase/flutterfire/issues/18059)). ([1e39ad1f](https://github.com/firebase/flutterfire/commit/1e39ad1f146ce23742731ceeb30ff36c440b816f))
 - **FEAT**(ios): migrate iOS to UIScene lifecycle ([#18054](https://github.com/firebase/flutterfire/issues/18054)). ([3ffa4110](https://github.com/firebase/flutterfire/commit/3ffa411098132fd5182a84be4e7a226106bc7451))

## 0.11.1+5

 - Update a dependency to the latest release.

## 0.11.1+4

 - Update a dependency to the latest release.

## 0.11.1+3

 - Update a dependency to the latest release.

## 0.11.1+2

 - Update a dependency to the latest release.

## 0.11.1+1

 - Update a dependency to the latest release.

## 0.11.1

 - **FEAT**(performance): add support for Pigeon. Update iOS to Swift and Android to Kotlin ([#17676](https://github.com/firebase/flutterfire/issues/17676)). ([9c2ab08a](https://github.com/firebase/flutterfire/commit/9c2ab08a41edd1ddb2e08aaf19d17fe85f64a7d7))

## 0.11.0+1

 - Update a dependency to the latest release.

## 0.11.0

> Note: This release has breaking changes.

 - **BREAKING** **FEAT**: bump iOS SDK to version 12.0.0 ([#17549](https://github.com/firebase/flutterfire/issues/17549)). ([b2619e68](https://github.com/firebase/flutterfire/commit/b2619e685fec897513483df1d7be347b64f95606))
 - **BREAKING** **FEAT**: bump Android SDK to version 34.0.0 ([#17554](https://github.com/firebase/flutterfire/issues/17554)). ([a5bdc051](https://github.com/firebase/flutterfire/commit/a5bdc051d40ee44e39cf0b8d2a7801bc6f618b67))

## 0.10.1+10

 - Update a dependency to the latest release.

## 0.10.1+9

 - Update a dependency to the latest release.

## 0.10.1+8

 - Update a dependency to the latest release.

## 0.10.1+7

 - Update a dependency to the latest release.

## 0.10.1+6

 - Update a dependency to the latest release.

## 0.10.1+5

 - Update a dependency to the latest release.

## 0.10.1+4

 - Update a dependency to the latest release.

## 0.10.1+3

 - Update a dependency to the latest release.

## 0.10.1+2

 - Update a dependency to the latest release.

## 0.10.1+1

 - Update a dependency to the latest release.

## 0.10.1

 - **FEAT**(perf): Swift Package Manager support ([#16849](https://github.com/firebase/flutterfire/issues/16849)). ([9231dd0c](https://github.com/firebase/flutterfire/commit/9231dd0c99d3745ce4174b8c91acbbe93bfcdeb1))

## 0.10.0+11

 - Update a dependency to the latest release.

## 0.10.0+10

 - Update a dependency to the latest release.

## 0.10.0+9

 - Update a dependency to the latest release.

## 0.10.0+8

 - **FIX**(all,apple): use modular headers to import ([#13400](https://github.com/firebase/flutterfire/issues/13400)). ([d7d2d4b9](https://github.com/firebase/flutterfire/commit/d7d2d4b93e7c00226027fffde46699f3d5388a41))

## 0.10.0+7

 - Update a dependency to the latest release.

## 0.10.0+6

 - Update a dependency to the latest release.

## 0.10.0+5

 - **DOCS**: remove reference to flutter.io and firebase.flutter.dev ([#13152](https://github.com/firebase/flutterfire/issues/13152)). ([5f0874b9](https://github.com/firebase/flutterfire/commit/5f0874b91e28a203dd62d37d391e5760c91f5729))

## 0.10.0+4

 - Update a dependency to the latest release.

## 0.10.0+3

 - Update a dependency to the latest release.

## 0.10.0+2

 - Update a dependency to the latest release.

## 0.10.0+1

 - Update a dependency to the latest release.

## 0.10.0

> Note: This release has breaking changes.

 - **BREAKING** **REFACTOR**: android plugins require `minSdk 21`, auth requires `minSdk 23` ahead of android BOM `>=33.0.0` ([#12873](https://github.com/firebase/flutterfire/issues/12873)). ([52accfc6](https://github.com/firebase/flutterfire/commit/52accfc6c39d6360d9c0f36efe369ede990b7362))
 - **BREAKING** **REFACTOR**: bump all iOS deployment targets to iOS 13 ahead of Firebase iOS SDK `v11` breaking change ([#12872](https://github.com/firebase/flutterfire/issues/12872)). ([de0cea2c](https://github.com/firebase/flutterfire/commit/de0cea2c3c36694a76361be784255986fac84a43))

## 0.9.4+7

 - Update a dependency to the latest release.

## 0.9.4+6

 - Update a dependency to the latest release.

## 0.9.4+5

 - Update a dependency to the latest release.

## 0.9.4+4

 - Update a dependency to the latest release.

## 0.9.4+3

 - Update a dependency to the latest release.

## 0.9.4+2

 - Update a dependency to the latest release.

## 0.9.4+1

 - Update a dependency to the latest release.

## 0.9.4

 - **FEAT**(android): Bump `compileSdk` version of Android plugins to latest stable (34) ([#12566](https://github.com/firebase/flutterfire/issues/12566)). ([e891fab2](https://github.com/firebase/flutterfire/commit/e891fab291e9beebc223000b133a6097e066a7fc))

## 0.9.3+19

 - Update a dependency to the latest release.

## 0.9.3+18

 - Update a dependency to the latest release.

## 0.9.3+17

 - Update a dependency to the latest release.

## 0.9.3+16

 - Update a dependency to the latest release.

## 0.9.3+15

 - Update a dependency to the latest release.

## 0.9.3+14

 - Update a dependency to the latest release.

## 0.9.3+13

 - Update a dependency to the latest release.

## 0.9.3+12

 - Update a dependency to the latest release.

## 0.9.3+11

 - Update a dependency to the latest release.

## 0.9.3+10

 - Update a dependency to the latest release.

## 0.9.3+9

 - **DOCS**: change old documentation links of packages in README files ([#12136](https://github.com/firebase/flutterfire/issues/12136)). ([24b9ac7e](https://github.com/firebase/flutterfire/commit/24b9ac7ec29fc9ca466c0941c2cff26d75b8568d))

## 0.9.3+8

 - Update a dependency to the latest release.

## 0.9.3+7

 - Update a dependency to the latest release.

## 0.9.3+6

 - Update a dependency to the latest release.

## 0.9.3+5

 - Update a dependency to the latest release.

## 0.9.3+4

 - Update a dependency to the latest release.

## 0.9.3+3

 - Update a dependency to the latest release.

## 0.9.3+2

 - Update a dependency to the latest release.

## 0.9.3+1

 - Update a dependency to the latest release.

## 0.9.3

 - **FEAT**: Full support of AGP 8 ([#11699](https://github.com/firebase/flutterfire/issues/11699)). ([bdb5b270](https://github.com/firebase/flutterfire/commit/bdb5b27084d225809883bdaa6aa5954650551927))

## 0.9.2+7

 - Update a dependency to the latest release.

## 0.9.2+6

 - Update a dependency to the latest release.

## 0.9.2+5

 - Update a dependency to the latest release.

## 0.9.2+4

 - Update a dependency to the latest release.

## 0.9.2+3

 - Update a dependency to the latest release.

## 0.9.2+2

 - Update a dependency to the latest release.

## 0.9.2+1

 - Update a dependency to the latest release.

## 0.9.2

 - **FEAT**: update dependency constraints to `sdk: '>=2.18.0 <4.0.0'` `flutter: '>=3.3.0'` ([#10946](https://github.com/firebase/flutterfire/issues/10946)). ([2772d10f](https://github.com/firebase/flutterfire/commit/2772d10fe510dcc28ec2d37a26b266c935699fa6))

## 0.9.1+2

 - **FIX**: add support for AGP 8.0 ([#10901](https://github.com/firebase/flutterfire/issues/10901)). ([a3b96735](https://github.com/firebase/flutterfire/commit/a3b967354294c295a9be8d699a6adb7f4b1dba7f))

## 0.9.1+1

 - Update a dependency to the latest release.

## 0.9.1

 - **FEAT**: bump dart sdk constraint to 2.18 ([#10618](https://github.com/firebase/flutterfire/issues/10618)). ([f80948a2](https://github.com/firebase/flutterfire/commit/f80948a28b62eead358bdb900d5a0dfb97cebb33))

## 0.9.0+16

 - Update a dependency to the latest release.

## 0.9.0+15

 - **FIX**(performance,android): fix NullPointerException errors and remove suppressed warnings ([#10560](https://github.com/firebase/flutterfire/issues/10560)). ([a54d33df](https://github.com/firebase/flutterfire/commit/a54d33df6fdc4ccb3ef0b9e955e502b750aa592b))

## 0.9.0+14

 - Update a dependency to the latest release.

## 0.9.0+13

 - Update a dependency to the latest release.

## 0.9.0+12

 - Update a dependency to the latest release.

## 0.9.0+11

 - **REFACTOR**: replace deprecated API: `Tasks.call()` ([#10361](https://github.com/firebase/flutterfire/issues/10361)). ([22407847](https://github.com/firebase/flutterfire/commit/2240784774d6673319fdb32a90c52beb015d3714))
 - **FIX**: fix a crash that could occur with httpMetricStart when disabling collection ([#10392](https://github.com/firebase/flutterfire/issues/10392)). ([db67962b](https://github.com/firebase/flutterfire/commit/db67962b50269de7ebacc496e163fb8bb6608a12))

## 0.9.0+10

 - **FIX**: fix a crash that would occur when creating a trace with performance collection disabled ([#10243](https://github.com/firebase/flutterfire/issues/10243)). ([0a15ecbe](https://github.com/firebase/flutterfire/commit/0a15ecbe31a5730a6f8be2218c756a5d167e5bbd))

## 0.9.0+9

 - **REFACTOR**: refactor underlying implementation for the "handler system" so the handlers are generated on native side ([#9334](https://github.com/firebase/flutterfire/issues/9334)). ([08a4be6c](https://github.com/firebase/flutterfire/commit/08a4be6c0e86a3288bb6fcafd301f1519b7915ba))

## 0.9.0+8

 - Update a dependency to the latest release.

## 0.9.0+7

 - Update a dependency to the latest release.

## 0.9.0+6

 - Update a dependency to the latest release.

## 0.9.0+5

 - Update a dependency to the latest release.

## 0.9.0+4

 - Update a dependency to the latest release.

## 0.9.0+3

 - **REFACTOR**: add `verify` to `QueryPlatform` and change internal `verifyToken` API to `verify` ([#9711](https://github.com/firebase/flutterfire/issues/9711)). ([c99a842f](https://github.com/firebase/flutterfire/commit/c99a842f3e3f5f10246e73f51530cc58c42b49a3))

## 0.9.0+2

 - Update a dependency to the latest release.

## 0.9.0+1

 - Update a dependency to the latest release.

## 0.9.0

> Note: This release has breaking changes.

 - **BREAKING** **FEAT**: Firebase iOS SDK version: `10.0.0` ([#9708](https://github.com/firebase/flutterfire/issues/9708)). ([9627c56a](https://github.com/firebase/flutterfire/commit/9627c56a37d657d0250b6f6b87d0fec1c31d4ba3))

## 0.8.3+3

 - Update a dependency to the latest release.

## 0.8.3+2

 - Update a dependency to the latest release.

## 0.8.3+1

 - Update a dependency to the latest release.

## 0.8.3

 - **FEAT**: Bump Firebase iOS SDK to 9.5.0 ([#9492](https://github.com/firebase/flutterfire/issues/9492)). ([d246ba2a](https://github.com/firebase/flutterfire/commit/d246ba2aeec3da0bf5e2b4171ea2d1ec67618226))

## 0.8.2+4

 - Update a dependency to the latest release.

## 0.8.2+3

 - Update a dependency to the latest release.

## 0.8.2+2

 - Update a dependency to the latest release.

## 0.8.2+1

 - Update a dependency to the latest release.

## 0.8.2

 - **FEAT**: upgrade to support v9.8.1 Firebase JS SDK ([#8235](https://github.com/firebase/flutterfire/issues/8235)). ([4b417af5](https://github.com/firebase/flutterfire/commit/4b417af574bb8a32ca8e4b3ab2ff253a22be9903))

## 0.8.1+1

 - **FIX**: bump `firebase_core_platform_interface` version to fix previous release. ([bea70ea5](https://github.com/firebase/flutterfire/commit/bea70ea5cbbb62cbfd2a7a74ae3a07cb12b3ee5a))

## 0.8.1

 - **FEAT**: Bump Firebase iOS SDK to `9.2.0` (#8594). ([79610162](https://github.com/firebase/flutterfire/commit/79610162460b8877f3bc727464a7065106f08079))

## 0.8.0+14

 - **REFACTOR**: use `firebase.google.com` link for `homepage` in `pubspec.yaml` (#8737). ([5d5d4d21](https://github.com/firebase/flutterfire/commit/5d5d4d213233158971d7cb896a250d050e95e1a6))
 - **REFACTOR**: use "firebase" instead of "FirebaseExtended" as organisation in all links for this repository (#8791). ([d90b8357](https://github.com/firebase/flutterfire/commit/d90b8357db01d65e753021358668f0b129713e6b))
 - **DOCS**: point to "firebase.google" domain for hyperlinks in the usage section of `README.md` files (for the missing packages) (#8818). ([5bda8c92](https://github.com/firebase/flutterfire/commit/5bda8c92be1651a941d1285d36e885ee0b967b11))

## 0.8.0+13

 - Update a dependency to the latest release.

## 0.8.0+12

 - Update a dependency to the latest release.

## 0.8.0+11

 - Update a dependency to the latest release.

## 0.8.0+10

 - Update a dependency to the latest release.

## 0.8.0+9

 - Update a dependency to the latest release.

## 0.8.0+8

 - Update a dependency to the latest release.

## 0.8.0+7

 - **FIX**: update all Dart SDK version constraints to Dart >= 2.16.0 (#8184). ([df4a5bab](https://github.com/firebase/flutterfire/commit/df4a5bab3c029399b4f257a5dd658d302efe3908))

## 0.8.0+6

 - **FIX**: Fix firebase_performance not recording response payload size on Android. (#8154). ([46d8bc0f](https://github.com/firebase/flutterfire/commit/46d8bc0f205f24b1e160333ddb76200543f48c89))

## 0.8.0+5

 - Update a dependency to the latest release.

## 0.8.0+4

 - **FIX**: bump Android `compileSdkVersion` to 31 (#7726). ([a9562bac](https://github.com/firebase/flutterfire/commit/a9562bac60ba927fb3664a47a7f7eaceb277dca6))

## 0.8.0+3

 - Update a dependency to the latest release.

## 0.8.0+2

 - Update a dependency to the latest release.

## 0.8.0+1

 - Update a dependency to the latest release.

## 0.8.0

> Note: This release has breaking changes.

The Firebase Performance plugin has been heavily reworked to bring it inline with the federated plugin setup along with adding new features,
documentation and updating unit and end-to-end tests.

- General
 - Collecting metric and attribute data was previously an asynchronous task. The API has been reworked to better reflect other Firebase APIs, whereby
   setting such data is now a synchronous task. Once a trace or HTTP metric stops, data will be sent to the Firebase services in a single operation.
   Because of this, breaking changes are introduced to support the new API.

- **`FirebasePerformance`**
  - **BREAKING**: `HttpMetric().putAttribute()` method is now synchronous.
  - **BREAKING**: `HttpMetric().removeAttribute()` method is now synchronous.
  - **BREAKING**: `HttpMetric().getAttribute()` method is now synchronous.
  - **BREAKING**: `HttpMetric().getAttributes()` method is now synchronous.
  - **BREAKING**: `Trace().putAttribute()` method is now synchronous.
  - **BREAKING**: `Trace().removeAttribute()` method is now synchronous.
  - **BREAKING**: `Trace().getAttribute()` method is now synchronous.
  - **BREAKING**: `Trace().getAttributes()` method is now synchronous.
  - **BREAKING**: `Trace().incrementMetric()` method is now synchronous.
  - **BREAKING**: `Trace().setMetric()` method is now synchronous.
  - **BREAKING**: `Trace().getMetric()` method is now synchronous.

## 0.7.1+5

 - Update a dependency to the latest release.

## 0.7.1+4

 - Update a dependency to the latest release.

## 0.7.1+3

 - Update a dependency to the latest release.

## 0.7.1+2

 - **REFACTOR**: remove deprecated Flutter Android v1 Embedding usages, including in example app (#7158).
 - **CHORE**: update Gradle versions used in Android example app (#7054).

## 0.7.1+1

 - **DOCS**: remove usage of private link address (#6986).
 - **CHORE**: update gradle version across packages (#7054).

## 0.7.1

 - **FIX**: fix the token verification. (#6912).
 - **FEAT**: add web support to the plugin (#6920).
 - **CHORE**: fix analyze issues (#6977).

## 0.7.0+9

 - **REFACTOR**: create interface plugin that federates the main plugin (#6851).

## 0.7.0+8

 - Update a dependency to the latest release.

## 0.7.0+7

 - **REFACTOR**: add all perf API usage to the firebase_performance example app.
 - **REFACTOR**: move plugin to a subdirectory.
 - **CHORE**: update v2 embedding support (#6506).

## 0.7.0+6

 - **REFACTOR**: add all perf API usage to the firebase_performance example app.
 - **REFACTOR**: move plugin to a subdirectory.

## 0.7.0+5

 - Update a dependency to the latest release.

## 0.7.0+4

 - Update a dependency to the latest release.

## 0.7.0+3

 - Update a dependency to the latest release.

## 0.7.0+2

 - Update a dependency to the latest release.

## 0.7.0+1

 - **FIX**: allow null values for `requestPayloadSize` and `responsePayloadSize` (#1711).

## 0.7.0

> Note: This release has breaking changes.

 - **BREAKING** **FEAT**: Migrate firebase_performance to sound null safety (#5540).

## 0.6.0+2

 - Update a dependency to the latest release.

## 0.6.0+1

 - **DOCS**: remove incorrect ARCHS in ios examples (#5450).
 - **CHORE**: bump min Dart SDK constraint to 2.12.0 (#5430).
 - **CHORE**: publish packages (#5429).
 - **CHORE**: merge all analysis_options.yaml into one (#5329).
 - **CHORE**: enable lints in firebase_performance (#5253).
 - **CHORE**: publish packages.

## 0.6.0

 - This version is not null-safe but has been created to allow compatibility with other null-safe FlutterFire packages such as `firebase_core`.

## 0.5.0

 - **BREAKING** **FEAT**: forward port to firebase-ios-sdk v7.3.0.
   - Due to this SDK upgrade, iOS 10 is now the minimum supported version by FlutterFire. Please update your build target version.

## 0.4.3

 - **FEAT**: bump android `com.android.tools.build` & `'com.google.gms:google-services` versions (#4269).
 - **CHORE**: publish packages.
 - **CHORE**: bump gradle wrapper to 5.6.4 (#4158).

## 0.4.2

 - **FEAT**: bump compileSdkVersion to 29 (#3975).
 - **FEAT**: bump `compileSdkVersion` to 29 in preparation for upcoming Play Store requirement.
 - **CHORE**: publish packages.
 - **CHORE**: publish packages.

## 0.4.1

 - **FEAT**: bump compileSdkVersion to 29 (#3975).
 - **FEAT**: update Firebase iOS SDK version to 6.33.0 (from 6.26.0).
 - **CHORE**: bump perf example min android sdk for multidex purposes.

## 0.4.0+2

 - Update a dependency to the latest release.

## 0.4.0+1

 - **FIX**: local dependencies in example apps (#3319).
 - **CHORE**: intellij cleanup (#3326).

## 0.4.0

* Depend on `firebase_core`.
* Firebase iOS SDK versions are now locked to use the same version defined in
  `firebase_core`.
* Firebase Android SDK versions are now using the Firebase Bill of Materials (BoM)
  to specify individual SDK versions. BoM version is also sourced from
  `firebase_core`.
* Allow iOS to be imported as a module.

## 0.3.2

* Update lower bound of dart dependency to 2.0.0.

## 0.3.1+8

* Fix for missing UserAgent.h compilation failures.

## 0.3.1+7

* Replace deprecated `getFlutterEngine` call on Android.

## 0.3.1+6

* Make the pedantic dev_dependency explicit.

## 0.3.1+5

* Remove the deprecated `author:` field from pubspec.yaml
* Migrate the plugin to the pubspec platforms manifest.
* Bump the minimum Flutter version to 1.10.0.

## 0.3.1+4

* Skip flaky driver tests.

## 0.3.1+3

* Fixed analyzer warnings about unused fields.

## 0.3.1+2

* Updated README instructions for contributing for consistency with other Flutterfire plugins.

## 0.3.1+1

* Remove AndroidX warning.

## 0.3.1

* Support v2 embedding. This will remain compatible with the original embedding and won't require
app migration.

## 0.3.0+5

* Update documentation to reflect new repository location.
* Update unit tests to call `TestWidgetsFlutterBinding.ensureInitialized`.

## 0.3.0+4

* Update google-services Android gradle plugin to 4.3.0 in documentation and examples.

## 0.3.0+3

* Fix bug that caused `invokeMethod` to fail with Dart code obfuscation

## 0.3.0+2

* Fix bug preventing this plugin from working with hot restart.

## 0.3.0+1

* Automatically use version from pubspec.yaml when reporting usage to Firebase.

## 0.3.0

* **Breaking Change** Removed `Trace.incrementCounter`. Please use `Trace.incrementMetric`.
* Assertion errors are no longer thrown for incorrect input for `Trace`s and `HttpMetric`s.
* You can now get entire list of attributes from `Trace` and `HttpMetric` with `getAttributes()`.
* Added access to `Trace` value `name`.
* Added access to `HttpMetric` values `url` and `HttpMethod`.

## 0.2.0

* Update Android dependencies to latest.

## 0.1.1

* Deprecate `Trace.incrementCounter` and add `Trace.incrementMetric`.
* Additional integration testing.

## 0.1.0+4

* Remove deprecated methods for iOS.
* Fix bug where `Trace` attributes were not set correctly.

## 0.1.0+3

* Log messages about automatic configuration of the default app are now less confusing.

## 0.1.0+2

* Fixed bug where `Traces` and `HttpMetrics` weren't being passed to Firebase on iOS.

## 0.1.0+1

* Log a more detailed warning at build time about the previous AndroidX
  migration.

## 0.1.0

* **Breaking change**. Migrate from the deprecated original Android Support
  Library to AndroidX. This shouldn't result in any functional changes, but it
  requires any Android apps using this plugin to [also
  migrate](https://developer.android.com/jetpack/androidx/migrate) if they're
  using the original support library.

## 0.0.8+1

* Bump Android dependencies to latest.

## 0.0.8

* Set http version to be compatible with flutter_test.

## 0.0.7

* Added missing http package dependency.

## 0.0.6

* Bump Android and Firebase dependency versions.

## 0.0.5

Added comments explaining the time it takes to see performance results.

## 0.0.4

* Formatted code, updated comments, and removed unnecessary files.

## 0.0.3

* Updated Gradle tooling to match Android Studio 3.1.2.

## 0.0.2

* Added HttpMetric for monitoring for specific network requests.

## 0.0.1

* Initial Release.
