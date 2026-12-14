## 13.2.0

 - **FIX**(database): generate 0-based childKeys for List values in MethodChannelDataSnapshot. ([#18825](https://github.com/firebase/flutterfire/issues/18825)). ([f683003b](https://github.com/firebase/flutterfire/commit/f683003bbe01d3f514a016c85ad85b8eaf1fb690))
 - **FIX**(database,android): stop a pending transaction handler from blocking the database forever ([#18836](https://github.com/firebase/flutterfire/issues/18836)). ([97d01dd5](https://github.com/firebase/flutterfire/commit/97d01dd5631bf7079fdd5e66d240958e88f4c6da))
 - **FIX**(apple): resolve one Firebase iOS SDK version from firebase_core ([#18987](https://github.com/firebase/flutterfire/issues/18987)). ([3110f179](https://github.com/firebase/flutterfire/commit/3110f1799a1820aa3f2653e443e8a550a4685919))
 - **FEAT**(core): bump Firebase iOS SDK to 13.3.0 ([#19062](https://github.com/firebase/flutterfire/issues/19062)). ([b00891fe](https://github.com/firebase/flutterfire/commit/b00891fedc5ad57317e0a81407069d7865501690))

## 13.1.0

 - **FIX**: pass analyze and format on Flutter 3.50 ([#18950](https://github.com/firebase/flutterfire/issues/18950)). ([e5339880](https://github.com/firebase/flutterfire/commit/e53398808f6d78b293d4ac1455f296b9257a096d))
 - **FEAT**(android): detect built-in Kotlin instead of checking the AGP version ([#18355](https://github.com/firebase/flutterfire/issues/18355)). ([4376b824](https://github.com/firebase/flutterfire/commit/4376b824405005092630aef97a5b7f31a394aaa7))
 - **FEAT**(android): migrate plugins to built-in Kotlin on Flutter 3.44 ([#18922](https://github.com/firebase/flutterfire/issues/18922)). ([1abe0561](https://github.com/firebase/flutterfire/commit/1abe05614d03f22782f597f847c1fc9c8c57f016))
 - **DOCS**(database): mark Windows support as development-only ([#18910](https://github.com/firebase/flutterfire/issues/18910)). ([030cdbfb](https://github.com/firebase/flutterfire/commit/030cdbfbd2201da57d0f27a2a09971c0f48d60aa))

## 13.0.1

 - **FIX**(android): replace Groovy space-assignment in plugin build.gradle files ([#18837](https://github.com/firebase/flutterfire/issues/18837)). ([09e913ac](https://github.com/firebase/flutterfire/commit/09e913acd98fa25ea6ff547141e7caf421b7b02d))

## 13.0.0

> Note: This release has breaking changes.

 - **FIX**(apple): build on Firebase Apple SDK 13 and require macOS 11 for Swift packages ([#18783](https://github.com/firebase/flutterfire/issues/18783)). ([aca14eab](https://github.com/firebase/flutterfire/commit/aca14eab5305d80011af473bc7dd289ef71b75e8))
 - **FIX**(android): build on Firebase BoM 35 and require minSdk 24 ([#18782](https://github.com/firebase/flutterfire/issues/18782)). ([7555707d](https://github.com/firebase/flutterfire/commit/7555707dec23382dfce1e7841c00446a21c9a406))
 - **BREAKING** **FEAT**: bump Firebase iOS SDK to 13.0.0 ([#18771](https://github.com/firebase/flutterfire/issues/18771)). ([dbf7f754](https://github.com/firebase/flutterfire/commit/dbf7f7543a37386f7e8e314d8344be82b0483b77))

## 12.6.0

 - **FEAT**(core): bump Firebase iOS SDK to 12.19.0 ([#18683](https://github.com/firebase/flutterfire/issues/18683)). ([35e39637](https://github.com/firebase/flutterfire/commit/35e39637f4cbef0d70043047f80d6f6e80daf8fe))

## 12.5.0

 - **FIX**(ci): bump Kotlin Gradle plugin to 2.3.0 ([#18600](https://github.com/firebase/flutterfire/issues/18600)). ([4c3865e2](https://github.com/firebase/flutterfire/commit/4c3865e2e56bf59904a9f48a6e70f0f963df2cda))
 - **FIX**(ci): align Android toolchain and analyzer with Flutter 3.47 ([#18566](https://github.com/firebase/flutterfire/issues/18566)). ([87ace849](https://github.com/firebase/flutterfire/commit/87ace8496fec75c461f3b29a9b8a85d46e286957))
 - **FIX**(database,windows): fix transaction threwing and native error codes dropped ([#18559](https://github.com/firebase/flutterfire/issues/18559)). ([12f5f32b](https://github.com/firebase/flutterfire/commit/12f5f32b20ad379e7923fd1c22a66ce22f869bf5))
 - **FEAT**: bump Firebase iOS SDK to 12.18.0 ([#18596](https://github.com/firebase/flutterfire/issues/18596)). ([07febc37](https://github.com/firebase/flutterfire/commit/07febc37617ab8b4f6f06e7208baa6a15ce2ef70))

## 12.4.7

 - **FIX**(app_check): sync SPM pins to 12.17.0 and fix Windows Activate override after [#18505](https://github.com/firebase/flutterfire/issues/18505) ([#18515](https://github.com/firebase/flutterfire/issues/18515)). ([ce1f6e05](https://github.com/firebase/flutterfire/commit/ce1f6e05e2d2645c414f8e731d3d082436caa012))

## 12.4.6

 - Update a dependency to the latest release.

## 12.4.5

 - Update a dependency to the latest release.

## 12.4.4

 - **FIX**(database,iOS): prevent duplicate database instance initialization in `FLTFirebaseDatabasePlugin` ([#18373](https://github.com/firebase/flutterfire/issues/18373)). ([bad45287](https://github.com/firebase/flutterfire/commit/bad452875def7ec070ef3c11261eb8063f11f7de))

## 12.4.3

 - Update a dependency to the latest release.

## 12.4.2

 - Update a dependency to the latest release.

## 12.4.1

 - Update a dependency to the latest release.

## 12.4.0

 - **REFACTOR**(database,android): simplify query handling by extracting queryFromModifiers method ([#18221](https://github.com/firebase/flutterfire/issues/18221)). ([65d9bb71](https://github.com/firebase/flutterfire/commit/65d9bb7104f59de82010e3e82fd0ddddbf9a2e23))
 - **REFACTOR**: move all packages to workspace ([#18182](https://github.com/firebase/flutterfire/issues/18182)). ([6cdfcb10](https://github.com/firebase/flutterfire/commit/6cdfcb103da7be46ccb190d7e107d8c537aa1ff8))
 - **FIX**(database,android): fix a regression where rapidly opening and closing query streams on the same path could throw ([#18262](https://github.com/firebase/flutterfire/issues/18262)). ([e23347b6](https://github.com/firebase/flutterfire/commit/e23347b6ae96d2174c4c2b93fd60f40d31a221c7))
 - **FIX**(database,android): fix an issue where setPersistenceEnabled needed to be called first ([#18259](https://github.com/firebase/flutterfire/issues/18259)). ([11bdedfb](https://github.com/firebase/flutterfire/commit/11bdedfb356d2c84e352e26abfc79de4c5653089))
 - **FIX**(database): fix a regression with database localEvents handling ([#18257](https://github.com/firebase/flutterfire/issues/18257)). ([40fd2904](https://github.com/firebase/flutterfire/commit/40fd2904e4634d9257241c1c2e779aa5bfc61624))
 - **FEAT**: upgrade pigeon to version 26.3.4 ([#18205](https://github.com/firebase/flutterfire/issues/18205)). ([cb6b4aef](https://github.com/firebase/flutterfire/commit/cb6b4aeffc568755ea3eebe32b998f00237bf5ad))

## 12.3.0

 - **FEAT**(database,android): fix order issue ([#18142](https://github.com/firebase/flutterfire/issues/18142)). ([5dd661cb](https://github.com/firebase/flutterfire/commit/5dd661cb7b9efa9e02c1bc9233222860be8be7bd))
 - **FEAT**: use local firebase_core instead of remote SPM dependency ([#18141](https://github.com/firebase/flutterfire/issues/18141)). ([995caf40](https://github.com/firebase/flutterfire/commit/995caf400df80c0fde7151c651ccc6c0f756e381))

## 12.2.0

 - **FIX**(database,iOS): remove unnecessary order modifier checks in query construction ([#18134](https://github.com/firebase/flutterfire/issues/18134)). ([4fa10c36](https://github.com/firebase/flutterfire/commit/4fa10c36d195d4cd67c39d89984cfe5a1eee5d85))
 - **FIX**(android): remove kotlin-android since AGP 9 supports it ([#18059](https://github.com/firebase/flutterfire/issues/18059)). ([1e39ad1f](https://github.com/firebase/flutterfire/commit/1e39ad1f146ce23742731ceeb30ff36c440b816f))
 - **FEAT**(database,windows): add support for Realtime Database to windows ([#18079](https://github.com/firebase/flutterfire/issues/18079)). ([007689f9](https://github.com/firebase/flutterfire/commit/007689f99866582828a063d174c52ebba13ac0ef))
 - **FEAT**(ios): migrate iOS to UIScene lifecycle ([#18054](https://github.com/firebase/flutterfire/issues/18054)). ([3ffa4110](https://github.com/firebase/flutterfire/commit/3ffa411098132fd5182a84be4e7a226106bc7451))

## 12.1.4

 - Update a dependency to the latest release.

## 12.1.3

 - **FIX**(firebase_database): Add modifiers to keepSynced ref in android ([#17978](https://github.com/firebase/flutterfire/issues/17978)). ([8b1e05f6](https://github.com/firebase/flutterfire/commit/8b1e05f69544f22eaac568ea217cdce1299ded47))

## 12.1.2

 - **FIX**(database,iOS): ensure transaction handler calls are executed on the main thread ([#17953](https://github.com/firebase/flutterfire/issues/17953)). ([5f8c8e87](https://github.com/firebase/flutterfire/commit/5f8c8e874fcf5689a01830a5569fdad234637c1e))

## 12.1.1

 - **FIX**(database,android): improve type handling for startAt query modifier and add test for numeric startAt ([#17880](https://github.com/firebase/flutterfire/issues/17880)). ([bbb2895c](https://github.com/firebase/flutterfire/commit/bbb2895cc7d47ebb081b4fd8db186d0e8408da49))
 - **FIX**(database,Android): resolve limit modifier type casting ([#17867](https://github.com/firebase/flutterfire/issues/17867)). ([20152819](https://github.com/firebase/flutterfire/commit/20152819c6cd5d648718f266f80adeeb79fa5e97))
 - **FIX**(database): properly dispose event channel stream handler ([#17864](https://github.com/firebase/flutterfire/issues/17864)). ([0f9c4450](https://github.com/firebase/flutterfire/commit/0f9c44501cbcdb89963fd292fe595b24b83fdfe0))

## 12.1.0

 - **FEAT**(database): add support for Pigeon. Update iOS to Swift and Android to Kotlin ([#17686](https://github.com/firebase/flutterfire/issues/17686)). ([dac0b0bd](https://github.com/firebase/flutterfire/commit/dac0b0bd033b1c51446aedf0413740ef426877b8))

## 12.0.4

 - Update a dependency to the latest release.

## 12.0.3

 - Update a dependency to the latest release.

## 12.0.2

 - Update a dependency to the latest release.

## 12.0.1

 - Update a dependency to the latest release.

## 12.0.0

> Note: This release has breaking changes.

 - **BREAKING** **FEAT**: bump iOS SDK to version 12.0.0 ([#17549](https://github.com/firebase/flutterfire/issues/17549)). ([b2619e68](https://github.com/firebase/flutterfire/commit/b2619e685fec897513483df1d7be347b64f95606))
 - **BREAKING** **FEAT**: bump Android SDK to version 34.0.0 ([#17554](https://github.com/firebase/flutterfire/issues/17554)). ([a5bdc051](https://github.com/firebase/flutterfire/commit/a5bdc051d40ee44e39cf0b8d2a7801bc6f618b67))

## 11.3.10

 - Update a dependency to the latest release.

## 11.3.9

 - Update a dependency to the latest release.

## 11.3.8

 - Update a dependency to the latest release.

## 11.3.7

 - Update a dependency to the latest release.

## 11.3.6

 - Update a dependency to the latest release.

## 11.3.5

 - Update a dependency to the latest release.

## 11.3.4

 - Update a dependency to the latest release.

## 11.3.3

 - Update a dependency to the latest release.

## 11.3.2

 - Update a dependency to the latest release.

## 11.3.1

 - Update a dependency to the latest release.

## 11.3.0

 - Update a dependency to the latest release.

## 11.2.0

 - **FEAT**(database): Swift Package Manager support ([#16783](https://github.com/firebase/flutterfire/issues/16783)). ([1509c33e](https://github.com/firebase/flutterfire/commit/1509c33e0154df52e2d998a82f1eb832e4d13c84))

## 11.1.6

 - Update a dependency to the latest release.

## 11.1.5

 - Update a dependency to the latest release.

## 11.1.4

 - **FIX**(all,apple): use modular headers to import ([#13400](https://github.com/firebase/flutterfire/issues/13400)). ([d7d2d4b9](https://github.com/firebase/flutterfire/commit/d7d2d4b93e7c00226027fffde46699f3d5388a41))

## 11.1.3

 - Update a dependency to the latest release.

## 11.1.2

 - Update a dependency to the latest release.

## 11.1.1

 - Update a dependency to the latest release.

## 11.1.0

 - **FEAT**: bump iOS SDK to version 11.0.0 ([#13158](https://github.com/firebase/flutterfire/issues/13158)). ([c0e0c997](https://github.com/firebase/flutterfire/commit/c0e0c99703ea394d1bb873ac225c5fe3539b002d))
 - **DOCS**: remove reference to flutter.io and firebase.flutter.dev ([#13152](https://github.com/firebase/flutterfire/issues/13152)). ([5f0874b9](https://github.com/firebase/flutterfire/commit/5f0874b91e28a203dd62d37d391e5760c91f5729))

## 11.0.4

 - Update a dependency to the latest release.

## 11.0.3

 - Update a dependency to the latest release.

## 11.0.2

 - Update a dependency to the latest release.

## 11.0.1

 - Update a dependency to the latest release.

## 11.0.0

> Note: This release has breaking changes.

 - **BREAKING** **REFACTOR**: android plugins require `minSdk 21`, auth requires `minSdk 23` ahead of android BOM `>=33.0.0` ([#12873](https://github.com/firebase/flutterfire/issues/12873)). ([52accfc6](https://github.com/firebase/flutterfire/commit/52accfc6c39d6360d9c0f36efe369ede990b7362))
 - **BREAKING** **REFACTOR**: bump all iOS deployment targets to iOS 13 ahead of Firebase iOS SDK `v11` breaking change ([#12872](https://github.com/firebase/flutterfire/issues/12872)). ([de0cea2c](https://github.com/firebase/flutterfire/commit/de0cea2c3c36694a76361be784255986fac84a43))
 - **BREAKING** **REFACTOR**(database): remove deprecated API ahead of breaking change release ([#12862](https://github.com/firebase/flutterfire/issues/12862)). ([2a6d6f85](https://github.com/firebase/flutterfire/commit/2a6d6f85969b83f576e0b8538e7fdd9f6240d96c))

## 10.5.7

 - Update a dependency to the latest release.

## 10.5.6

 - **FIX**(database): sorting was not applied when database child changed. ([#12664](https://github.com/firebase/flutterfire/issues/12664)). ([c074de28](https://github.com/firebase/flutterfire/commit/c074de287f755a7157bcb494b219cec14ef57f7b))

## 10.5.5

 - **FIX**(database,web): Stop transaction & stream handling exceptions from throwing twice ([#12706](https://github.com/firebase/flutterfire/issues/12706)). ([9b3244f7](https://github.com/firebase/flutterfire/commit/9b3244f7f328095fd5887aac25debe77ecf3e569))

## 10.5.4

 - Update a dependency to the latest release.

## 10.5.3

 - Update a dependency to the latest release.

## 10.5.2

 - Update a dependency to the latest release.

## 10.5.1

 - Update a dependency to the latest release.

## 10.5.0

 - **FEAT**(android): Bump `compileSdk` version of Android plugins to latest stable (34) ([#12566](https://github.com/firebase/flutterfire/issues/12566)). ([e891fab2](https://github.com/firebase/flutterfire/commit/e891fab291e9beebc223000b133a6097e066a7fc))

## 10.4.11

 - Update a dependency to the latest release.

## 10.4.10

 - Update a dependency to the latest release.

## 10.4.9

 - Update a dependency to the latest release.

## 10.4.8

 - Update a dependency to the latest release.

## 10.4.7

 - Update a dependency to the latest release.

## 10.4.6

 - Update a dependency to the latest release.

## 10.4.5

 - Update a dependency to the latest release.

## 10.4.4

 - Update a dependency to the latest release.

## 10.4.3

 - Update a dependency to the latest release.

## 10.4.2

 - Update a dependency to the latest release.

## 10.4.1

 - **DOCS**: change old documentation links of packages in README files ([#12136](https://github.com/firebase/flutterfire/issues/12136)). ([24b9ac7e](https://github.com/firebase/flutterfire/commit/24b9ac7ec29fc9ca466c0941c2cff26d75b8568d))

## 10.4.0

 - **FEAT**(database,android): automatically map the host to 10.0.2.2  when using useDatabaseEmulator to match other plugins ([#11976](https://github.com/firebase/flutterfire/issues/11976)). ([6c6c589a](https://github.com/firebase/flutterfire/commit/6c6c589a953a43ba79aa20404a0380bcbefba140))

## 10.3.8

 - Update a dependency to the latest release.

## 10.3.7

 - **FIX**(analytics): fix the toString method on AnalyticsEventItem to print out its content ([#11977](https://github.com/firebase/flutterfire/issues/11977)). ([5fe96ece](https://github.com/firebase/flutterfire/commit/5fe96ece22847e29d2007afe2f6b85b3d6ce4b94))

## 10.3.6

 - Update a dependency to the latest release.

## 10.3.5

 - Update a dependency to the latest release.

## 10.3.4

 - Update a dependency to the latest release.

## 10.3.3

 - Update a dependency to the latest release.

## 10.3.2

 - Update a dependency to the latest release.

## 10.3.1

 - Update a dependency to the latest release.

## 10.3.0

 - **FEAT**: Full support of AGP 8 ([#11699](https://github.com/firebase/flutterfire/issues/11699)). ([bdb5b270](https://github.com/firebase/flutterfire/commit/bdb5b27084d225809883bdaa6aa5954650551927))

## 10.2.7

 - **FIX**(database,apple): ensure platform channel is invoked on main thread ([#11650](https://github.com/firebase/flutterfire/issues/11650)). ([d7133997](https://github.com/firebase/flutterfire/commit/d71339978bdd662080daa0bff392ccd6dc366a53))

## 10.2.6

 - Update a dependency to the latest release.

## 10.2.5

 - Update a dependency to the latest release.

## 10.2.4

 - Update a dependency to the latest release.

## 10.2.3

 - Update a dependency to the latest release.

## 10.2.2

 - Update a dependency to the latest release.

## 10.2.1

 - Update a dependency to the latest release.

## 10.2.0

 - **FEAT**: update dependency constraints to `sdk: '>=2.18.0 <4.0.0'` `flutter: '>=3.3.0'` ([#10946](https://github.com/firebase/flutterfire/issues/10946)). ([2772d10f](https://github.com/firebase/flutterfire/commit/2772d10fe510dcc28ec2d37a26b266c935699fa6))

## 10.1.2

 - **FIX**: add support for AGP 8.0 ([#10901](https://github.com/firebase/flutterfire/issues/10901)). ([a3b96735](https://github.com/firebase/flutterfire/commit/a3b967354294c295a9be8d699a6adb7f4b1dba7f))

## 10.1.1

 - Update a dependency to the latest release.

## 10.1.0

 - **FEAT**: bump dart sdk constraint to 2.18 ([#10618](https://github.com/firebase/flutterfire/issues/10618)). ([f80948a2](https://github.com/firebase/flutterfire/commit/f80948a28b62eead358bdb900d5a0dfb97cebb33))

## 10.0.16

 - Update a dependency to the latest release.

## 10.0.15

 - Update a dependency to the latest release.

## 10.0.14

 - Update a dependency to the latest release.

## 10.0.13

 - Update a dependency to the latest release.

## 10.0.12

 - Update a dependency to the latest release.

## 10.0.11

 - **DOCS**: remove duplicate wording in documentation ([#10229](https://github.com/firebase/flutterfire/issues/10229)). ([d4feb22e](https://github.com/firebase/flutterfire/commit/d4feb22e06899f0db9923264b5345e538a07fbac))

## 10.0.10

 - **REFACTOR**: upgrade project to remove warnings from Flutter 3.7 ([#10344](https://github.com/firebase/flutterfire/issues/10344)). ([e0087c84](https://github.com/firebase/flutterfire/commit/e0087c845c7526c11a4241a26d39d4673b0ad29d))

## 10.0.9

 - Update a dependency to the latest release.

## 10.0.8

 - **REFACTOR**: remove a deprecated FallThroughError ([#10143](https://github.com/firebase/flutterfire/issues/10143)). ([8af7fb41](https://github.com/firebase/flutterfire/commit/8af7fb41b754115e30b73619f3c272d901ab776f))

## 10.0.7

 - Update a dependency to the latest release.

## 10.0.6

 - **FIX**: cache the result of event.snapshot to be able to compare the value ([#9899](https://github.com/firebase/flutterfire/issues/9899)). ([5f32b812](https://github.com/firebase/flutterfire/commit/5f32b81248906f2502b196b26be2a67456373c70))

## 10.0.5

 - Update a dependency to the latest release.

## 10.0.4

 - Update a dependency to the latest release.

## 10.0.3

 - **REFACTOR**: add `verify` to `QueryPlatform` and change internal `verifyToken` API to `verify` ([#9711](https://github.com/firebase/flutterfire/issues/9711)). ([c99a842f](https://github.com/firebase/flutterfire/commit/c99a842f3e3f5f10246e73f51530cc58c42b49a3))

## 10.0.2

 - Update a dependency to the latest release.

## 10.0.1

 - Update a dependency to the latest release.

## 10.0.0

> Note: This release has breaking changes.

 - **BREAKING** **FEAT**: Firebase iOS SDK version: `10.0.0` ([#9708](https://github.com/firebase/flutterfire/issues/9708)). ([9627c56a](https://github.com/firebase/flutterfire/commit/9627c56a37d657d0250b6f6b87d0fec1c31d4ba3))

## 9.1.7

 - Update a dependency to the latest release.

## 9.1.6

 - **DOCS**: removed duplicate words in dart doc comment ([#9620](https://github.com/firebase/flutterfire/issues/9620)). ([cb980a6e](https://github.com/firebase/flutterfire/commit/cb980a6eb3cc08878ca6205e01e4d3e57add81cf))

## 9.1.5

 - Update a dependency to the latest release.

## 9.1.4

 - Update a dependency to the latest release.

## 9.1.3

 - Update a dependency to the latest release.

## 9.1.2

 - Update a dependency to the latest release.

## 9.1.1

 - Update a dependency to the latest release.

## 9.1.0

 - **FEAT**: `ServerValue.increment()` now correctly accepts a `num`  to support both integers and doubles. ([#9101](https://github.com/firebase/flutterfire/issues/9101)). ([35cce5b0](https://github.com/firebase/flutterfire/commit/35cce5b03fae00b1753fc9b6ed688c7f020a5007))

## 9.0.20

 - Update a dependency to the latest release.

## 9.0.19

 - Update a dependency to the latest release.

## 9.0.18

 - **FIX**: bump `firebase_core_platform_interface` version to fix previous release. ([bea70ea5](https://github.com/firebase/flutterfire/commit/bea70ea5cbbb62cbfd2a7a74ae3a07cb12b3ee5a))

## 9.0.17

 - Update a dependency to the latest release.

## 9.0.16

 - **REFACTOR**: use "firebase" instead of "FirebaseExtended" as organisation in all links for this repository (#8791). ([d90b8357](https://github.com/firebase/flutterfire/commit/d90b8357db01d65e753021358668f0b129713e6b))
 - **DOCS**: point to "firebase.google" domain for hyperlinks in the usage section of `README.md` files (#8814). ([78006e0d](https://github.com/firebase/flutterfire/commit/78006e0d5b9dce8038ce3606a43ddcbc8a4a71b9))

## 9.0.15

 - **REFACTOR**: use `firebase.google.com` link for `homepage` in `pubspec.yaml` (#8732). ([63aa1011](https://github.com/firebase/flutterfire/commit/63aa10118e3fa541b276fed5828bd7db368c5ebd))

## 9.0.14

 - Update a dependency to the latest release.

## 9.0.13

 - Update a dependency to the latest release.

## 9.0.12

 - Update a dependency to the latest release.

## 9.0.11

 - Update a dependency to the latest release.

## 9.0.10

 - Update a dependency to the latest release.

## 9.0.9

 - Update a dependency to the latest release.

## 9.0.8

 - **FIX**: update all Dart SDK version constraints to Dart >= 2.16.0 (#8184). ([df4a5bab](https://github.com/firebase/flutterfire/commit/df4a5bab3c029399b4f257a5dd658d302efe3908))

## 9.0.7

 - Update a dependency to the latest release.

## 9.0.6

 - **FIX**: Fix `MissingPluginException` caused by malformed EventChannel name. (#7859). ([b69be414](https://github.com/firebase/flutterfire/commit/b69be414d46afa047d44d96bb46878e48db594d8))

## 9.0.5

 - **FIX**: bump Android `compileSdkVersion` to 31 (#7726). ([a9562bac](https://github.com/firebase/flutterfire/commit/a9562bac60ba927fb3664a47a7f7eaceb277dca6))

## 9.0.4

 - **REFACTOR**: fix all `unnecessary_import` analyzer issues introduced with Flutter 2.8. ([7f0e82c9](https://github.com/firebase/flutterfire/commit/7f0e82c978a3f5a707dd95c7e9136a3e106ff75e))
 - **FIX**: remove trailing `/` from `databaseUrl` if present. (#7601). ([abe4c2c7](https://github.com/firebase/flutterfire/commit/abe4c2c7e3c9828ffc508d3be5da576e79eb3e73))

## 9.0.3

 - **FIX**: downgrade the Android min SDK to 19 (#7533). ([c657adec](https://github.com/firebase/flutterfire/commit/c657adeca078a83ad7157eba91179f3e3ddb5001))

## 9.0.2

 - **FIX**: web reference `path` should now correctly return a path string. ([f9995ce0](https://github.com/firebase/flutterfire/commit/f9995ce043d8d60d1e74077064f0df2226291738))
 - **FIX**: database path should default to `/` if no path specified rather than an empty string (fixes #7515). ([c33c3c93](https://github.com/firebase/flutterfire/commit/c33c3c931d7e4c654dd0b2cd23d800b43192d95d))

## 9.0.1

 - **FIX**: issue where setting a `databaseURL` can sometimes be ignored (fixes #7502) (#7510).
 - **FIX**: add missing `path` getter for Query (fixes #7495).
 - **DOCS**: fix changelog formatting.
 - **DOCS**: update documentation of `setPersistenceEnabled` to reflect updated return type (fixes #7496) (#7501).

## 9.0.0

> Note: This release has breaking changes.

Realtime Database has been fully reworked to bring the plugin inline with the federated plugin
setup, a more familiar API, better documentation and many more unit and end-to-end tests.

- General

  - Fixed an issue where providing a `Map` with `int` keys would crash.

- `FirebaseDatabase`

  - **DEPRECATED**: `FirebaseDatabase()` has now been deprecated in favor of `FirebaseDatabase.instanceFor()`.
  - **DEPRECATED**: `reference()` has now been deprecated in favor of `ref()`.
  - **NEW**: Added support for `ref()`, which allows you to provide an optional path to any database node rather than calling `child()`.
  - **NEW**: Add emulator support via `useDatabaseEmulator()`.
  - **NEW**: Add support for `refFromURL()`.
  - **BREAKING**: `setPersistenceEnabled()` is now synchronous.
  - **BREAKING**: `setPersistenceCacheSizeBytes()` is now synchronous.
  - **BREAKING**: `setLoggingEnabled()` is now synchronous.

- `DatabaseReference`

  - **BREAKING**: `parent` is now a getter (inline with the JavaScript API).
  - **BREAKING**: `root` is now a getter (inline with the JavaScript API).
  - **BREAKING**: `set()` now accepts an `Object?` value (rather than `dynamic`) and no longer accepts a priority.
  - **NEW**: Added support for `setWithPriority()`.
  - **NEW**: Added support for locally applying transaction results via the `applyLocally` property on `runTransaction`.

- `Query`

  - **NEW**: `once()` now accepts an optional `DatabaseEventType` (rather than just subscribing to the value).
  - **BREAKING**: `limitToFirst()` now asserts the value is positive.
  - **BREAKING**: `limitToLast()` now asserts the value is positive.

- `OnDisconnect`

  - **BREAKING**: `set()` now accepts an `Object?` value (rather than `dynamic`) and no longer accepts a priority.
  - **NEW**: Added support for `setWithPriority()`.

- `Event`

  - **BREAKING**: The `Event` class returned from database queries has been renamed to `DatabaseEvent`.

- **NEW**: `DatabaseEvent` (old `Event`)

  - The `DatabaseEventType` is now returned on the event.
  - The `previousChildKey` is now returned on the event (previously called `previousSiblingKey`).

- **NEW**: `DatabaseEventType`

  - A `DatabaseEventType` is now returned from a `DatabaseEvent`.

- `DataSnapshot`

  - **NEW**: Added support for accessing the priority via the `.priority` getter.
  - **NEW**: Added support for determining whether the snapshot has a child via `hasChild()`.
  - **NEW**: Added support for accessing a snapshot child node via `child()`.
  - **NEW**: Added support for iterating the child nodes of the snapshot via the `.children` getter.
    - **BREAKING** `snapshot.value` are no longer pre-sorted when using order queries, use `.children`
      if you need to iterate over your value keys in order.

- `TransactionResult`

  - **BREAKING**: The result of a transaction no longer returns a `DatabaseError`, instead handle errors of a transaction via a `Future` completion error.

- **NEW**: `Transaction`

  - **NEW**: Added `Transaction.success(value)` return this from inside your `TransactionHandler` to indicate a successful execution.
  - **NEW**: Added `Transaction.abort()` return this from inside your `TransactionHandler` to indicate that the transaction should be aborted.

- `TransactionHandler`

  - **BREAKING** Transaction handlers must now always return an instance of `Transaction` either via `Transaction.success()` or `Transaction.abort()`.

- `DatabaseError`
  - **BREAKING**: The `DatabaseError` class has been removed. Errors are now returned as a `FirebaseException` inline with the other plugins.

## 8.2.0

- **FEAT**: automatically inject Firebase JS SDKs (#7359).

## 8.1.0

- **FEAT**: support initializing default `FirebaseApp` instances from Dart (#6549).

## 8.0.2

- Update a dependency to the latest release.

## 8.0.1

- **REFACTOR**: remove deprecated Flutter Android v1 Embedding usages, including in example app (#7158).
- **FIX**: issue where using `List` values would error on transaction result (#7001).
- **DOCS**: update README with latest Firebase RTDB YouTube tutorial (#7149).
- **CHORE**: update Gradle versions used in Android example app (#7054).

## 8.0.0

> Note: This release has breaking changes.

- **FIX**: List of values erroring on transaction result (#7001).
- **CHORE**: update gradle version across packages (#7054).
- **BREAKING** **FEAT**: add initial support for Web.

## 7.2.2

- **REFACTOR**: firebase_database_platform_interface (#6668).
- **CHORE**: release firebase_database_platform_interface.
- **CHORE**: fix analyze issues (#6977).

## 7.2.1

- Update a dependency to the latest release.

## 7.2.0

- **STYLE**: enable additional lint rules (#6832).
- **FIX**: DataSnapshot is always present (#6754).
- **FEAT**: allow diagnostic logging for android/ios (#6763).
- **FEAT**: DataSnapshot.exists property.

## 7.1.2

- **DOCS**: update database example with increment() (#6518).
- **CHORE**: update v2 embedding support (#6506).
- **CHORE**: rm deprecated jcenter repository (#6431).

## 7.1.1

- Update a dependency to the latest release.

## 7.1.0

- **FEAT**: Add support for RTDB get method. (#6208).

## 7.0.0

- Graduate package to a stable release. See pre-releases prior to this version for changelog entries.

## 7.0.0-dev.3

- **FIX**: podspec osx version checking script should use a version range instead of a single fixed version.

## 7.0.0-dev.2

- **REFACTOR**: move `packages/firebase_database` to `packages/firebase_database/firebase_database` (#5887).

## 7.0.0-dev.1

- **FIX**: return ordered data (#5765).

## 7.0.0-dev.0

> Note: This release has breaking changes.

- **BREAKING** **REFACTOR**: Migrate to sound null-safety (#5441).

## 6.1.2

- **DOCS**: add example for connecting to the default database (#1306).
- **CHORE**: add repository urls to pubspecs (#5542).

## 6.1.1

- **DOCS**: remove incorrect ARCHS in ios examples (#5450).
- **CHORE**: bump min Dart SDK constraint to 2.12.0 (#5430).
- **CHORE**: publish packages (#5429).
- **CHORE**: merge all analysis_options.yaml into one (#5329).
- **CHORE**: publish packages.
- **CHORE**: enable lints for firebase_database (#5233).
- **CHORE**: rm dev dependencies breaking CI (#5221).

## 6.1.0

- This version is not null-safe but has been created to allow compatibility with other null-safe FlutterFire packages such as `firebase_core`.

## 6.0.0

> Note: This release has breaking changes.

- **FEAT**: add check on podspec to assist upgrading users deployment target.
- **BUILD**: commit Podfiles with 10.12 deployment target.
- **BUILD**: remove default sdk version, version should always come from firebase_core, or be user defined.
- **BUILD**: set macOS deployment target to 10.12 (from 10.11).
- **BREAKING** **BUILD**: set osx min supported platform version to 10.12.

## 5.0.0

- Update a dependency to the latest release.
- **BREAKING** **FEAT**: forward port to firebase-ios-sdk v7.3.0.
  - Due to this SDK upgrade, iOS 10 is now the minimum supported version by FlutterFire. Please update your build target version.

## 4.4.0

- **FEAT**: bump android `com.android.tools.build` & `'com.google.gms:google-services` versions (#4269).
- **CHORE**: publish packages.
- **CHORE**: bump gradle wrapper to 5.6.4 (#4158).

## 4.3.0

- **FEAT**: bump compileSdkVersion to 29 (#3975).
- **FEAT**: bump `compileSdkVersion` to 29 in preparation for upcoming Play Store requirement.
- **CHORE**: publish packages.
- **CHORE**: publish packages.

## 4.2.0

- **FEAT**: bump compileSdkVersion to 29 (#3975).
- **FEAT**: update Firebase iOS SDK version to 6.33.0 (from 6.26.0).

## 4.1.1

- Update a dependency to the latest release.

## 4.1.0

- **FIX**: local dependencies in example apps (#3319).
- **FEAT**: implement support for `ServerValue.increment(delta)` (#3109).
- **CHORE**: intellij cleanup (#3326).

## 4.0.0

- Add MacOS support.
- Add MacOS example.
- Firebase iOS SDK versions are now locked to use the same version defined in
  `firebase_core`.
- Firebase Android SDK versions are now using the Firebase Bill of Materials (BoM)
  to specify individual SDK versions. BoM version is also sourced from
  `firebase_core`.
- Allow iOS & MacOS plugins to be imported as modules.

## 3.1.6

- Update lower bound of dart dependency to 2.0.0.

## 3.1.5

- Fix (#81) Android setPersistenceCacheSizeBytes crash when Long value was provided.

## 3.1.4

- Fix for missing UserAgent.h compilation failures.

## 3.1.3

- Replace deprecated `getFlutterEngine` call on Android.

## 3.1.2

- Make the pedantic dev_dependency explicit.

## 3.1.1

- Remove the deprecated `author:` field from pubspec.yaml
- Migrate the plugin to the pubspec platforms manifest.
- Bump the minimum Flutter version to 1.10.0.

## 3.1.0

- Support Android V2 embedding.
- Migrate to using the new e2e test binding.

## 3.0.9

- Updated README instructions for contributing for consistency with other Flutterfire plugins.

## 3.0.8

- Remove AndroidX warning.

## 3.0.7

- Fix possible NullPointerException when plugin is registered without a valid Activity.

## 3.0.6

- Update documentation to reflect new repository location.
- Update unit tests to call `TestWidgetsFlutterBinding.ensureInitialized`.
- Remove executable bit on LICENSE file.

## 3.0.5

- Update google-services Android gradle plugin to 4.3.0 in documentation and examples.

## 3.0.4

- Updated transactions implementation on Android for compatibility with
  newer versions of Flutter engine that require channel calls be made
  on the UI thread.

## 3.0.3

- Automatically use version from pubspec.yaml when reporting usage to Firebase.

## 3.0.2

- Add missing template type parameter to `invokeMethod` calls.
- Bump minimum Flutter version to 1.5.0.

## 3.0.1

- Suppress deprecation warning for BinaryMessages. See: https://github.com/flutter/flutter/issues/33446

## 3.0.0

- Update Android dependencies to latest.

## 2.0.3

- Provide a `toString` implementation for `DatabaseError`.

## 2.0.2+1

- Added an integration test for transactions.

## 2.0.2

- Fix the issue that `getDictionaryFromError` always returns non nil result even when the parameter is nil.

## 2.0.1+3

- Fixing DatabaseReference.set unhandled exception which happened when a successful operation was performed.

## 2.0.1+2

- Log messages about automatic configuration of the default app are now less confusing.

## 2.0.1+1

- Remove categories.

## 2.0.1

- Log a more detailed warning at build time about the previous AndroidX
  migration.

## 2.0.0

- **Breaking change**. Migrate from the deprecated original Android Support
  Library to AndroidX. This shouldn't result in any functional changes, but it
  requires any Android apps using this plugin to [also
  migrate](https://developer.android.com/jetpack/androidx/migrate) if they're
  using the original support library.

  This was originally incorrectly pushed in the `1.1.0` update.

## 1.1.0+1

- **Revert the breaking 1.1.0 update**. 1.1.0 was known to be breaking and
  should have incremented the major version number instead of the minor. This
  revert is in and of itself breaking for anyone that has already migrated
  however. Anyone who has already migrated their app to AndroidX should
  immediately update to `2.0.0` instead. That's the correctly versioned new push
  of `1.1.0`.

## 1.1.0

- **BAD**. This was a breaking change that was incorrectly published on a minor
  version upgrade, should never have happened. Reverted by 1.1.0+1.

  "**Breaking change**. Migrate from the deprecated original Android Support
  Library to AndroidX. This shouldn't result in any functional changes, but it
  requires any Android apps using this plugin to [also
  migrate](https://developer.android.com/jetpack/androidx/migrate) if they're
  using the original support library."

## 1.0.5

- Bumped Android dependencies to latest.

## 1.0.4

- Bumped test and mockito versions to pick up Dart 2 support.

## 1.0.3

- Bump Android and Firebase dependency versions.

## 1.0.2

- Add `onDisconnect` support.

## 1.0.1

- Updated Gradle tooling to match Android Studio 3.1.2.

## 1.0.0

- Bump to released version

## 0.4.6

- Allow null value for `startAt`, `endAt` and `equalTo` queries on Android.

## 0.4.5

- Updated Google Play Services dependencies to version 15.0.0.

## 0.4.4

- Updated firebase_core dependency to ^0.2.2

## 0.4.3

- Simplified podspec for Cocoapods 1.5.0, avoiding link issues in app archives.

## 0.4.2

- Updated `firebase_core` dependency.
- Removed `meta` dependency.

## 0.4.1

- Fixes Dart 2 runtime cast error.

## 0.4.0

- **Breaking change**. Set SDK constraints to match the Flutter beta release.

## 0.3.6

- Fixed Dart 2 type errors.

## 0.3.5

- Enabled use in Swift projects.

## 0.3.4

- Allow null values for Query startAt, endAt, and equalTo

## 0.3.3

- Support to specify a database by URL if required

## 0.3.2

- Fix warnings from the Dart 2.0 analyzer.
- Simplified and upgraded Android project template to Android SDK 27.
- Updated package description.

## 0.3.1

- Fix function name collision when using Firebase Database and Cloud Firestore together on iOS.

## 0.3.0

- **Breaking change**. Upgraded to Gradle 4.1 and Android Studio Gradle plugin
  3.0.1. Older Flutter projects need to upgrade their Gradle setup as well in
  order to use this version of the plugin. Instructions can be found
  [here](https://github.com/flutter/flutter/wiki/Updating-Flutter-projects-to-Gradle-4.1-and-Android-Studio-Gradle-plugin-3.0.1).

## 0.2.0

- Support for multiple databases, new dependency on firebase_core
- Relax GMS dependency to 11.+

## 0.1.4

- Add FLT prefix to iOS types
- Avoid error when clearing FirebaseSortedList

## 0.1.3

- Fix memory leak in FirebaseAnimatedList
- Change GMS dependency to 11.4.+

## 0.1.2

- Change GMS dependency to 11.+

## 0.1.1

- Add RTDB transaction support.

## 0.1.0+1

- Aligned author name with rest of repo.

## 0.1.0

- **Breaking Change**: Added current list index to the type signature of itemBuilder for FirebaseAnimatedList.

## 0.0.14

- Fix FirebaseSortedList to show data changes.

## 0.0.13

- Fixed lingering value/child listeners.

## 0.0.12

- Updated to Firebase SDK to always use latest patch version for 11.0.x builds

## 0.0.11

- Fixes startAt/endAt on iOS when used without a key

## 0.0.10

- Added workaround for inconsistent numeric types when using keepSynced on iOS
- Bug fixes to Query handling

## 0.0.9

- Updated to Firebase SDK Version 11.0.1

## 0.0.8

- Added missing offline persistence and query functionality on Android
- Fixed startAt query behavior on iOS
- Persistence methods no longer throw errors on failure, return false instead
- Updates to docs and tests

## 0.0.7

- Fixed offline persistence on iOS

## 0.0.6

- Various APIs added to FirebaseDatabase and Query
- Added removal and priority to DatabaseReference
- Improved documentation
- Added unit tests

## 0.0.5

- Fixed analyzer warnings

## 0.0.4

- Removed stub code and replaced it with support for more event types, paths, auth
- Improved example

## 0.0.3

- Updated README.md
- Bumped buildToolsVersion to 25.0.3
- Added example app

## 0.0.2

- Fix compilation error

## 0.0.1

- Initial Release
