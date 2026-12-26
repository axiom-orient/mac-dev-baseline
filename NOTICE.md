# 출처와 공개 범위

- [chezmoi diff](https://www.chezmoi.io/reference/commands/diff/)와 [apply](https://www.chezmoi.io/reference/commands/apply/)처럼, 예상되는 변경과 실제 적용을 분리했습니다. 일반 설정 파일 전체를 동기화하는 기능은 포함하지 않았습니다.
- [thoughtbot/laptop](https://github.com/thoughtbot/laptop)은 개발용 Mac 초기화를 스크립트로 제공하는 사례입니다. 여기서는 패키지 설치나 셸 구성 교체가 아닌 **확인·선택·복구**만 다룹니다.
- [Homebrew Bundle](https://docs.brew.sh/Brew-Bundle-and-Brewfile)은 의존성을 선언적으로 관리하는 별도 도구입니다. 이 키트 자체에는 그 의존성 또는 자동 설치 단계가 없습니다.
- 사용자가 이미 보유한 [macOS Finder 경로 막대](https://support.apple.com/ko-kr/guide/mac-help/mchlp1774/mac), [파일 확장자](https://support.apple.com/ko-kr/guide/mac-help/mchlp2304/mac), [Terminal 시작·기본 프로필](https://support.apple.com/ko-kr/guide/terminal/trml5856b1f2/mac)을 대상으로 합니다. 내부 설정 키와 시스템 프리셋 형식은 OS마다 바뀔 수 있습니다. 검증할 수 없으면 강제 적용하지 않습니다.

위 도구의 코드, 개별 테마·색상표·글꼴, Apple Terminal 프로필, 개인 영수증·로그를 배포하지 않습니다. Apple 기본 프리셋은 프로그램 실행 시 해당 Mac의 시스템 앱에서 읽습니다. 저장소 공개와 별개로 이 프로젝트의 오픈소스 라이선스는 아직 지정하지 않았습니다.
