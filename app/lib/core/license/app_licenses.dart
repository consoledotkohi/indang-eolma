import 'package:flutter/foundation.dart';

/// 앱 정보와 오픈소스 라이선스 고지.
///
/// Flutter 기본 라이선스 목록(`LicenseRegistry`)에는 pub 패키지의 LICENSE가
/// 자동으로 들어오지만, 번들 폰트 Pretendard는 패키지가 아니라 `assets/fonts/`에
/// 직접 넣은 파일이라 빠진다. 폰트 파일의 name 테이블에 박힌 라이선스 문구
/// (SIL Open Font License 1.1, `assets/fonts/README.md` 참고)를 그대로 옮겨 적어
/// 앱 시작 시 목록에 더한다.
abstract final class AppLicenses {
  /// 라이선스 화면에 보여 줄 앱 이름 · 버전 · 저작권 표기.
  static const String appName = '인당얼마';
  static const String appVersion = '0.1.0';
  static const String appLegalese = '© 0.12px';

  static bool _registered = false;

  /// 앱 시작 시 한 번 부른다 — Pretendard 폰트 라이선스를 기본 목록에 더한다.
  ///
  /// 파일 읽기나 `dart:io` 없이 상수 문자열만 등록하므로 iOS · Android · 웹
  /// 어디서나 같은 코드로 동작한다. 실제 목록은 라이선스 화면을 열 때 만든다.
  static void register() {
    if (_registered) {
      return;
    }
    _registered = true;
    LicenseRegistry.addLicense(_pretendardLicense);
  }

  static Stream<LicenseEntry> _pretendardLicense() async* {
    yield const LicenseEntryWithLineBreaks(<String>[
      'Pretendard',
    ], pretendardLicenseText);
  }

  /// Pretendard 1.309 — 저작권 표기와 SIL Open Font License 1.1 전문.
  static const String pretendardLicenseText = '''
Pretendard 1.309
Copyright © 2023 Kil Hyung-jin (길형진).

This Font Software is licensed under the SIL Open Font License, Version 1.1.
This license is copied below, and is also available with a FAQ at:
https://openfontlicense.org

-----------------------------------------------------------
SIL OPEN FONT LICENSE Version 1.1 - 26 February 2007
-----------------------------------------------------------

PREAMBLE
The goals of the Open Font License (OFL) are to stimulate worldwide
development of collaborative font projects, to support the font creation
efforts of academic and linguistic communities, and to provide a free and
open framework in which fonts may be shared and improved in partnership
with others.

The OFL allows the licensed fonts to be used, studied, modified and
redistributed freely as long as they are not sold by themselves. The
fonts, including any derivative works, can be bundled, embedded,
redistributed and/or sold with any software provided that any reserved
names are not used by derivative works. The fonts and derivatives,
however, cannot be released under any other type of license. The
requirement for fonts to remain under this license does not apply
to any document created using the fonts or their derivatives.

DEFINITIONS
"Font Software" refers to the set of files released by the Copyright
Holder(s) under this license and clearly marked as such. This may
include source files, build scripts and documentation.

"Reserved Font Name" refers to any names specified as such after the
copyright statement(s).

"Original Version" refers to the collection of Font Software components as
distributed by the Copyright Holder(s).

"Modified Version" refers to any derivative made by adding to, deleting,
or substituting -- in part or in whole -- any of the components of the
Original Version, by changing formats or by porting the Font Software to a
new environment.

"Author" refers to any designer, engineer, programmer, technical
writer or other person who contributed to the Font Software.

PERMISSION & CONDITIONS
Permission is hereby granted, free of charge, to any person obtaining
a copy of the Font Software, to use, study, copy, merge, embed, modify,
redistribute, and sell modified and unmodified copies of the Font
Software, subject to the following conditions:

1) Neither the Font Software nor any of its individual components,
in Original or Modified Versions, may be sold by itself.

2) Original or Modified Versions of the Font Software may be bundled,
redistributed and/or sold with any software, provided that each copy
contains the above copyright notice and this license. These can be
included either as stand-alone text files, human-readable headers or
in the appropriate machine-readable metadata fields within text or
binary files as long as those fields can be easily viewed by the user.

3) No Modified Version of the Font Software may use the Reserved Font
Name(s) unless explicit written permission is granted by the corresponding
Copyright Holder. This restriction only applies to the primary font name as
presented to the users.

4) The name(s) of the Copyright Holder(s) or the Author(s) of the Font
Software shall not be used to promote, endorse or advertise any
Modified Version, except to acknowledge the contribution(s) of the
Copyright Holder(s) and the Author(s) or with their explicit written
permission.

5) The Font Software, modified or unmodified, in part or in whole,
must be distributed entirely under this license, and must not be
distributed under any other license. The requirement for fonts to
remain under this license does not apply to any document created
using the Font Software.

TERMINATION
This license becomes null and void if any of the above conditions are
not met.

DISCLAIMER
THE FONT SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO ANY WARRANTIES OF
MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT
OF COPYRIGHT, PATENT, TRADEMARK, OR OTHER RIGHT. IN NO EVENT SHALL THE
COPYRIGHT HOLDER BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY,
INCLUDING ANY GENERAL, SPECIAL, INDIRECT, INCIDENTAL, OR CONSEQUENTIAL
DAMAGES, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING
FROM, OUT OF THE USE OR INABILITY TO USE THE FONT SOFTWARE OR FROM
OTHER DEALINGS IN THE FONT SOFTWARE.
''';
}
