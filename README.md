# mac-dev-baseline

A small, offline-first macOS settings kit. **Inspect first. Preview the difference. Apply one change when you choose.**

새 Mac에서 Finder·Terminal·개발 도구 상태를 확인합니다. 기본 명령은 **조회만** 합니다. 설치 스크립트나 데몬이 아니며, 앱·파일·캐시를 정리하지 않습니다. 개인 테마·계정·설정 사본도 이 저장소에 없습니다.

## 1. 받아서 확인

Git이 이미 준비된 Mac에서 다음을 실행하세요. 처음이라면 GitHub에서 코드를 먼저 읽어도 됩니다. macOS의 Git 런처가 개발 도구를 요구할 수 있지만 이 키트가 대신 설치하지는 않습니다.

```sh
git clone --branch v1.0.0 --depth 1 https://github.com/axiom-orient/mac-dev-baseline.git
cd mac-dev-baseline
./mac-dev --version
./mac-dev
./mac-dev plan
```

`./mac-dev`는 Finder에 **명시적으로 저장된** 값, Terminal 선택 상태, 선택된 Xcode와 SDK 메타데이터, Rust·Homebrew 실행 파일 유무, Chrome 앱 버전과 여유 공간을 읽습니다. 사용자 정의 Terminal 프로필 이름은 숨깁니다. `./mac-dev plan`은 Finder의 각 항목을 `MATCH`, `WOULD SET`, `BLOCKED`로 표시합니다. `absent`는 저장된 값이 없다는 뜻이지 현재 화면이 반대로 보인다는 뜻은 아닙니다.

- 도구만: `./mac-dev toolchain`, 브라우저만: `./mac-dev browser`. 앱을 열거나 프로젝트에서 `rustc`·`cargo`·`brew`를 실행하지 않습니다. 출력은 설치·컴파일·공증 검증을 대신하지 않습니다.
- 전체 사용법: `./mac-dev --help`. 실행 권한을 요구하는 항목은 실제 선택이 있는 `apply`와 `restore`입니다. `plan`과 `audit`은 영수증을 만들지 않습니다.

## 2. 필요할 때 한 가지씩 적용

**Finder** — 확장자와 경로 막대는 표시하고 상태 막대는 숨깁니다. 숨김 파일·보기 방식·Dock은 바꾸지 않습니다.

```sh
./mac-dev finder plan
./mac-dev finder apply
```

**Terminal** — 현재 설치된 Apple Terminal이 기본 제공하는 프리셋 중 **이름을 직접 선택**합니다. 기본 명령 또는 Finder 적용으로 Terminal까지 바뀌지 않습니다.

```sh
./mac-dev terminal presets
./mac-dev terminal plan Basic
./mac-dev terminal apply Basic
```

변경이 필요하고 Terminal이 실행 중이면 적용하지 않습니다. Terminal에서 바로 명령을 실행해 보류됐다면 작업을 잃지 않도록 정상적으로 종료한 뒤, 이미 사용하는 IDE 터미널 등 다른 로컬 셸에서 다시 확인하세요. 강제 종료하거나 원격 서비스를 켜지 마세요. 현재·목표 프로필 중 하나라도 원래 Apple 프리셋과 다르거나 비교할 수 없으면 그대로 보존합니다. 이름이 같은 `Basic`도 예외가 아닙니다. 완전히 새 설정인 경우에만 **그 Mac의 시스템 앱**에서 기본 프로필 목록을 초기화할 수 있습니다. 관리 정책도 우회하지 않습니다.

**개인 테마는 선택 사항**입니다. 재배포 권한이 확인된 프로필을 소유자가 [Terminal 설정에서 직접 가져오고 선택](https://support.apple.com/ko-kr/guide/terminal/trml4299c696/mac)할 수 있습니다. 이 도구는 외부 테마를 설치하거나 개인 프로필을 내보내지 않습니다. 본인 프로필을 이 저장소에 커밋하지 마세요.

## 3. 취소·복구

실제 변경 전에 로컬 영수증 ID를 표시합니다. 한 번 더 적용해도 값이 같으면 새 영수증을 만들지 않습니다. 열린 Finder 창은 즉시 갱신되지 않을 수 있습니다. 영수증 ID는 다음 예시가 아니라 **출력된 값**을 쓰세요.

```sh
./mac-dev finder restore finder3.XXXXXXXX
./mac-dev terminal restore theme3.XXXXXXXX
```

- 영수증은 `~/Library/Application Support/MacDevBaseline-public-v1/`에 사용자 전용으로 보관합니다. 운영체제 식별자 원문과 다른 앱 설정을 저장소나 네트워크에 보내지 않습니다. 복구 시 설치 표식 및 영수증별 난수로 만든 Mac·로컬 계정 지문을 다시 대조합니다. 다른 환경이거나 값을 확인할 수 없으면 거절합니다.
- 이것은 실수 방지용이며 암호화·사용자 인증 또는 파일 위변조 방지 장치가 아닙니다. 하드웨어/계정 교체 시 복구가 거절될 수 있고, 동일 ID까지 복제된 VM은 구별하지 못할 수 있습니다.
- 부분 적용 후 자동 복구가 실패하면 영수증과 수동 복구 명령을 표시합니다. 다른 사용자가 값을 편집했거나 잠금이 남았으면 현재 상태부터 확인하세요. 잠금을 무조건 지우거나 자동으로 다시 쓰지 않습니다.
- 이 공개판은 **다른 형식의 영수증을 가져오지 않습니다**. 기존 도구의 폴더나 개인 백업은 제거·이관하지 않습니다. 충돌을 막기 위해 동일 설정을 제어하는 두 도구를 동시에 실행하지 마세요.

## 4. 최초 개발 환경에서 결정할 최소 항목

| 할 일 | 선택 기준 |
|---|---|
| 시스템·복구 | [macOS 업데이트](https://support.apple.com/ko-kr/108382)를 확인합니다. [FileVault](https://support.apple.com/ko-kr/guide/mac-help/mh11785/mac)와 [백업·시험 복원](https://support.apple.com/ko-kr/104984)은 본인이 결정합니다. 이 프로그램은 키나 백업 내용을 조회하지 않습니다. |
| 개발 도구 | Apple 앱이 필요하면 [Xcode와 필요한 플랫폼](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools)만 선택합니다. 전체 Xcode가 요구사항을 충족하면 별도 CLT를 중복 설치하지 않습니다. Rust는 필요할 때 [minimal 프로필](https://rust-lang.github.io/rustup/concepts/profiles.html)부터 시작합니다. |
| 패키지·서비스 | 실제 프로젝트 의존성이 없다면 추가 설치 0개도 정상입니다. 이미 Homebrew를 쓴다면 필요한 패키지만 [Brewfile](https://docs.brew.sh/Brew-Bundle-and-Brewfile)에 선언할 수 있습니다. 이 저장소는 Brewfile을 실행하지 않습니다. |
| 용량 | 기본은 필요한 프로세스만 필요할 때 실행하는 것입니다. SSH·컨테이너·DB를 상시 켜지 않으며 캐시를 자동 삭제하지 않습니다. 배포 기록인 .xcarchive와 dSYM, 개인 파일은 보존합니다. |

**검증:** `./mac-dev self-test`와 `./tests/regression.sh`는 임시 자료로만 적용·반복·복구를 연습합니다. 자세한 범위는 [검증 안내](TESTING.md), 채택한 기존 방식과 공개 범위는 [출처·배포 안내](NOTICE.md)를 보세요.
