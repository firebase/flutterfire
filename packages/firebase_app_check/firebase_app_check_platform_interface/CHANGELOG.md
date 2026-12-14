## 0.5.3+5

 - **FEAT**(app_check): allow Swift Package Manager builds without the reCAPTCHA Enterprise SDK ([#18981](https://github.com/firebase/flutterfire/issues/18981)). ([479a27bb](https://github.com/firebase/flutterfire/commit/479a27bb36a6b0a54b3704c4f6b9eeade4aea7ed))
 - **FEAT**(firebase_app_check,windows): add custom App Check provider support ([#18576](https://github.com/firebase/flutterfire/issues/18576)). ([4b71d1d8](https://github.com/firebase/flutterfire/commit/4b71d1d8377b116de1987780ff8f616e803d91f1))

## 0.5.2+4

 - **FEAT**(android): migrate plugins to built-in Kotlin on Flutter 3.44 ([#18922](https://github.com/firebase/flutterfire/issues/18922)). ([1abe0561](https://github.com/firebase/flutterfire/commit/1abe05614d03f22782f597f847c1fc9c8c57f016))

## 0.5.1+3

 - Update a dependency to the latest release.

## 0.5.0+2

> Note: This release has breaking changes.

Migration: replace removed `activate` parameters `webProvider` / `androidProvider` / `appleProvider` with `providerWeb` / `providerAndroid` / `providerApple`.

 - **DOCS**(app_check): document native configure() workaround on Apple ([#18614](https://github.com/firebase/flutterfire/issues/18614)). ([4566e70f](https://github.com/firebase/flutterfire/commit/4566e70f961264bdecaed5909b1380814d23be09))
 - **BREAKING** **REFACTOR**(app_check): remove deprecated activate provider parameters ([#18779](https://github.com/firebase/flutterfire/issues/18779)). ([90bea4ed](https://github.com/firebase/flutterfire/commit/90bea4edd78eea274fe5b43778c5e036bf51be31))

## 0.4.2+1

 - Update a dependency to the latest release.

## 0.4.2

 - **FEAT**(appcheck): rCE provider api update ([#18505](https://github.com/firebase/flutterfire/issues/18505)). ([a56649a4](https://github.com/firebase/flutterfire/commit/a56649a41539c559a08e4f566128db8de390c284))
 - **FEAT**(appcheck): getTokenResult ([#18492](https://github.com/firebase/flutterfire/issues/18492)). ([361f7199](https://github.com/firebase/flutterfire/commit/361f7199a1a6f930a7ad298c7f4eb3f1d5e6bb0d))

## 0.4.1+2

 - Update a dependency to the latest release.

## 0.4.1+1

 - Update a dependency to the latest release.

## 0.4.1

 - **FEAT**(appcheck): appcheck reCAPTCHA mobile support (gradually rolling out) ([#18261](https://github.com/firebase/flutterfire/issues/18261)). ([036a860a](https://github.com/firebase/flutterfire/commit/036a860a0e66d46b5c57eb3df3a0f9e5846ef00b))

## 0.4.0+2

 - Update a dependency to the latest release.

## 0.4.0+1

 - Update a dependency to the latest release.

## 0.4.0

 - Bump platform interface a major version due to pigeon dependency update

 - **REFACTOR**: move all packages to workspace ([#18182](https://github.com/firebase/flutterfire/issues/18182)). ([6cdfcb10](https://github.com/firebase/flutterfire/commit/6cdfcb103da7be46ccb190d7e107d8c537aa1ff8))
 - **FIX**: update core, auth and app-check logic so internal resources on method channels are properly disposed ([#18268](https://github.com/firebase/flutterfire/issues/18268)). ([a0de4ed8](https://github.com/firebase/flutterfire/commit/a0de4ed86b0dff89bb9e557f2a54f38cd2546016))
 - **FIX**(app_check): fix an issue with debug token that would sometime not be passed properly ([#18258](https://github.com/firebase/flutterfire/issues/18258)). ([b0bc6e8f](https://github.com/firebase/flutterfire/commit/b0bc6e8f0e92aed2f3da99725eff85b3cf358282))
 - **FEAT**: upgrade pigeon to version 26.3.4 ([#18205](https://github.com/firebase/flutterfire/issues/18205)). ([cb6b4aef](https://github.com/firebase/flutterfire/commit/cb6b4aeffc568755ea3eebe32b998f00237bf5ad))

## 0.3.0

 - **FEAT**(app_check,windows): add support for AppCheck for Windows ([#18140](https://github.com/firebase/flutterfire/issues/18140)). ([81f30325](https://github.com/firebase/flutterfire/commit/81f30325fc926fe94b630e49f56b795c781a4cbe))

## 0.2.2

 - **FEAT**(messaging,web): add support for debug tokens on Web ([#18057](https://github.com/firebase/flutterfire/issues/18057)). ([b853386e](https://github.com/firebase/flutterfire/commit/b853386e987d686eab4b8fd9b8dad14eda97479c))

## 0.2.1+5

 - Update a dependency to the latest release.

## 0.2.1+4

 - Update a dependency to the latest release.

## 0.2.1+3

 - Update a dependency to the latest release.

## 0.2.1+2

 - Update a dependency to the latest release.

## 0.2.1+1

 - **FIX**(app_check): Deprecate androidProvider and appleProvider parameters in activate method ([#17742](https://github.com/firebase/flutterfire/issues/17742)). ([4e7f800e](https://github.com/firebase/flutterfire/commit/4e7f800e94a895c6553bd3c1595b4f06ac69bb81))

## 0.2.1

 - **FEAT**(app-check): Debug token support for the activate method ([#17723](https://github.com/firebase/flutterfire/issues/17723)). ([3c638264](https://github.com/firebase/flutterfire/commit/3c638264565d902ddbe4dff5bb027aef9e1c2140))

## 0.2.0+1

 - Update a dependency to the latest release.

## 0.2.0

> Note: This release has breaking changes.

 - **BREAKING** **FEAT**(app-check): remove deprecated functions ([#17561](https://github.com/firebase/flutterfire/issues/17561)). ([3e4302c4](https://github.com/firebase/flutterfire/commit/3e4302c4281d1d39c140ff116643d700cd3c5ace))

## 0.1.1+10

 - Update a dependency to the latest release.

## 0.1.1+9

 - Update a dependency to the latest release.

## 0.1.1+8

 - Update a dependency to the latest release.

## 0.1.1+7

 - Update a dependency to the latest release.

## 0.1.1+6

 - Update a dependency to the latest release.

## 0.1.1+5

 - Update a dependency to the latest release.

## 0.1.1+4

 - Update a dependency to the latest release.

## 0.1.1+3

 - Update a dependency to the latest release.

## 0.1.1+2

 - Update a dependency to the latest release.

## 0.1.1+1

 - Update a dependency to the latest release.

## 0.1.1


 - **FIX**: Remove dart:io imports for analytics, auth and app check ([#16827](https://github.com/firebase/flutterfire/issues/16827)). ([8c7f57c4](https://github.com/firebase/flutterfire/commit/8c7f57c4a181b8cae3b0d2ba564682ad7d68f484))

## 0.1.0+41

 - Update a dependency to the latest release.

## 0.1.0+40

 - Update a dependency to the latest release.

## 0.1.0+39

 - Update a dependency to the latest release.

## 0.1.0+38

 - Update a dependency to the latest release.

## 0.1.0+37

 - Update a dependency to the latest release.

## 0.1.0+36

 - Update a dependency to the latest release.

## 0.1.0+35

 - Update a dependency to the latest release.

## 0.1.0+34

 - Update a dependency to the latest release.

## 0.1.0+33

 - Update a dependency to the latest release.

## 0.1.0+32

 - Update a dependency to the latest release.

## 0.1.0+31

 - Update a dependency to the latest release.

## 0.1.0+30

 - Update a dependency to the latest release.

## 0.1.0+29

 - Update a dependency to the latest release.

## 0.1.0+28

 - Update a dependency to the latest release.

## 0.1.0+27

 - Update a dependency to the latest release.

## 0.1.0+26

 - Update a dependency to the latest release.

## 0.1.0+25

 - Update a dependency to the latest release.

## 0.1.0+24

 - Update a dependency to the latest release.

## 0.1.0+23

 - Update a dependency to the latest release.

## 0.1.0+22

 - Update a dependency to the latest release.

## 0.1.0+21

 - Update a dependency to the latest release.

## 0.1.0+20

 - Update a dependency to the latest release.

## 0.1.0+19

 - Update a dependency to the latest release.

## 0.1.0+18

 - Update a dependency to the latest release.

## 0.1.0+17

 - Update a dependency to the latest release.

## 0.1.0+16

 - Update a dependency to the latest release.

## 0.1.0+15

 - Update a dependency to the latest release.

## 0.1.0+14

 - Update a dependency to the latest release.

## 0.1.0+13

 - Update a dependency to the latest release.

## 0.1.0+12

 - Update a dependency to the latest release.

## 0.1.0+11

 - Update a dependency to the latest release.

## 0.1.0+10

 - Update a dependency to the latest release.

## 0.1.0+9

 - Update a dependency to the latest release.

## 0.1.0+8

 - Update a dependency to the latest release.

## 0.1.0+7

 - Update a dependency to the latest release.

## 0.1.0+6

 - Update a dependency to the latest release.

## 0.1.0+5

 - Update a dependency to the latest release.

## 0.1.0+4

 - Update a dependency to the latest release.

## 0.1.0+3

 - Update a dependency to the latest release.

## 0.1.0+2

 - Update a dependency to the latest release.

## 0.1.0+1

 - Update a dependency to the latest release.

## 0.1.0

> Note: This release has breaking changes.

 - **BREAKING** **FEAT**(app-check,web): support for `ReCaptchaEnterpriseProvider`. User facing API updated. ([#11573](https://github.com/firebase/flutterfire/issues/11573)). ([09825edd](https://github.com/firebase/flutterfire/commit/09825edd0e1ecd609e2046fdefda439ce4099087))

## 0.0.9+2

 - **FIX**(firebase_app_check): fix typo in code comment ([#11207](https://github.com/firebase/flutterfire/issues/11207)). ([57225a91](https://github.com/firebase/flutterfire/commit/57225a9104b0af7b9da274a90d68372c224dd7be))

## 0.0.9+1

 - Update a dependency to the latest release.

## 0.0.9

 - **FEAT**(app-check): support for `getLimitedUseToken()` API ([#11091](https://github.com/firebase/flutterfire/issues/11091)). ([9db9326f](https://github.com/firebase/flutterfire/commit/9db9326fe503c31299c9685449150e809543974e))

## 0.0.8+3

 - Update a dependency to the latest release.

## 0.0.8+2

 - Update a dependency to the latest release.

## 0.0.8+1

 - Update a dependency to the latest release.

## 0.0.8

 - **FEAT**: update dependency constraints to `sdk: '>=2.18.0 <4.0.0'` `flutter: '>=3.3.0'` ([#10946](https://github.com/firebase/flutterfire/issues/10946)). ([2772d10f](https://github.com/firebase/flutterfire/commit/2772d10fe510dcc28ec2d37a26b266c935699fa6))
 - **FEAT**: update libraries to be compatible with Flutter 3.10.0 ([#10944](https://github.com/firebase/flutterfire/issues/10944)). ([e1f5a5ea](https://github.com/firebase/flutterfire/commit/e1f5a5ea798c54f19d1d2f7b8f2250f8819f44b7))

## 0.0.7

 - **FEAT**: upgrade to dart 3 compatible dependencies ([#10890](https://github.com/firebase/flutterfire/issues/10890)). ([4bd7e59b](https://github.com/firebase/flutterfire/commit/4bd7e59b1f2b09a2230c49830159342dd4592041))

## 0.0.6+2

 - **FIX**(app-check): use correct `getAppCheckToken()` method. Print out debug token for iOS. ([#10819](https://github.com/firebase/flutterfire/issues/10819)). ([66909a9c](https://github.com/firebase/flutterfire/commit/66909a9c5b10e85f93565cbc308fdbee4ec6f607))

## 0.0.6+1

 - Update a dependency to the latest release.

## 0.0.6

 - **FEAT**: bump dart sdk constraint to 2.18 ([#10618](https://github.com/firebase/flutterfire/issues/10618)). ([f80948a2](https://github.com/firebase/flutterfire/commit/f80948a28b62eead358bdb900d5a0dfb97cebb33))

## 0.0.5+17

 - Update a dependency to the latest release.

## 0.0.5+16

 - Update a dependency to the latest release.

## 0.0.5+15

 - Update a dependency to the latest release.

## 0.0.5+14

 - Update a dependency to the latest release.

## 0.0.5+13

 - Update a dependency to the latest release.

## 0.0.5+12

 - Update a dependency to the latest release.

## 0.0.5+11

 - Update a dependency to the latest release.

## 0.0.5+10

 - Update a dependency to the latest release.

## 0.0.5+9

 - Update a dependency to the latest release.

## 0.0.5+8

 - Update a dependency to the latest release.

## 0.0.5+7

 - Update a dependency to the latest release.

## 0.0.5+6

 - Update a dependency to the latest release.

## 0.0.5+5

 - **REFACTOR**: add `verify` to `QueryPlatform` and change internal `verifyToken` API to `verify` ([#9711](https://github.com/firebase/flutterfire/issues/9711)). ([c99a842f](https://github.com/firebase/flutterfire/commit/c99a842f3e3f5f10246e73f51530cc58c42b49a3))

## 0.0.5+4

 - Update a dependency to the latest release.

## 0.0.5+3

 - Update a dependency to the latest release.

## 0.0.5+2

 - Update a dependency to the latest release.

## 0.0.5+1

 - **FIX**: Exceptions inside Query.snapshots() and more now have a stack trace that correctly points to the invocation of the throwing method ([#9639](https://github.com/firebase/flutterfire/issues/9639)). ([2f7adcb7](https://github.com/firebase/flutterfire/commit/2f7adcb777cd6bc4e3b5b3dd03c975c725bacef7))

## 0.0.5

 - **FEAT**: provide `androidDebugProvider` boolean for android debug provider & update app check example app ([#9412](https://github.com/firebase/flutterfire/issues/9412)). ([f1f26748](https://github.com/firebase/flutterfire/commit/f1f26748615c7c9d406e1d3d605e2987e1134ee7))

## 0.0.4+17

 - Update a dependency to the latest release.

## 0.0.4+16

 - Update a dependency to the latest release.

## 0.0.4+15

 - Update a dependency to the latest release.

## 0.0.4+14

 - Update a dependency to the latest release.

## 0.0.4+13

 - Update a dependency to the latest release.

## 0.0.4+12

 - Update a dependency to the latest release.

## 0.0.4+11

 - Update a dependency to the latest release.

## 0.0.4+10

 - **FIX**: bump `firebase_core_platform_interface` version to fix previous release. ([bea70ea5](https://github.com/firebase/flutterfire/commit/bea70ea5cbbb62cbfd2a7a74ae3a07cb12b3ee5a))

## 0.0.4+9

 - Update a dependency to the latest release.

## 0.0.4+8

 - **REFACTOR**: use "firebase" instead of "FirebaseExtended" as organisation in all links for this repository (#8791). ([d90b8357](https://github.com/firebase/flutterfire/commit/d90b8357db01d65e753021358668f0b129713e6b))

## 0.0.4+7

 - Update a dependency to the latest release.

## 0.0.4+6

 - Update a dependency to the latest release.

## 0.0.4+5

 - Update a dependency to the latest release.

## 0.0.4+4

 - Update a dependency to the latest release.

## 0.0.4+3

 - Update a dependency to the latest release.

## 0.0.4+2

 - Update a dependency to the latest release.

## 0.0.4+1

 - **FIX**: update all Dart SDK version constraints to Dart >= 2.16.0 (#8184). ([df4a5bab](https://github.com/firebase/flutterfire/commit/df4a5bab3c029399b4f257a5dd658d302efe3908))

## 0.0.4

 - **FEAT**: refactor error handling to preserve stack traces on platform exceptions (#8156). ([6ac77d99](https://github.com/firebase/flutterfire/commit/6ac77d99042de2a1950f89b35972e3ee1116dc9f))

## 0.0.3+5

 - Update a dependency to the latest release.

## 0.0.3+4

 - Update a dependency to the latest release.

## 0.0.3+3

 - **REFACTOR**: fix all `unnecessary_import` analyzer issues introduced with Flutter 2.8. ([7f0e82c9](https://github.com/firebase/flutterfire/commit/7f0e82c978a3f5a707dd95c7e9136a3e106ff75e))

## 0.0.3+2

 - Update a dependency to the latest release.

## 0.0.3+1

 - Update a dependency to the latest release.

## 0.0.3

 - **FEAT**: add token apis and documentation (#7419).

## 0.0.2

 - **FEAT**: add token apis and documentation (#7419).

## 0.0.1+10

 - Update a dependency to the latest release.

## 0.0.1+9

 - Update a dependency to the latest release.

## 0.0.1+8

 - Update a dependency to the latest release.

## 0.0.1+7

 - Update a dependency to the latest release.

## 0.0.1+6

 - Update a dependency to the latest release.

## 0.0.1+5

 - Update a dependency to the latest release.

## 0.0.1+4

 - Update a dependency to the latest release.

## 0.0.1+3

 - Update a dependency to the latest release.

## 0.0.1+2

 - Update a dependency to the latest release.

## 0.0.1+1

 - Update a dependency to the latest release.

# 0.0.1

- Initial release.
