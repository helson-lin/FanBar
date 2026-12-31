# FanBar — 무료 오픈 소스 Mac 팬 제어 앱

[한국어 홈페이지](https://getfanbar.com/ko) · [English](https://getfanbar.com/)

FanBar는 macOS 메뉴 막대에서 CPU, GPU, SSD, 배터리 온도와 팬 속도를 확인할 수 있는 무료 오픈 소스 앱입니다. RPM을 고정하거나 온도에 따른 팬 곡선을 만들 수 있습니다. macOS 11 Big Sur 이상을 실행하고 AppleSMC를 통해 팬 데이터를 읽을 수 있는 Apple Silicon 및 Intel Mac을 지원합니다.

설정 → 일반 → 인터페이스 언어에서 한국어, 영어, 중국어 간체와 번체, 일본어, 러시아어, 프랑스어, 독일어로 재시작 없이 전환할 수 있습니다.

## 주요 기능

- 메뉴 막대에서 CPU 온도와 평균 팬 속도를 확인하고, 팬 속도에 맞춰 회전하는 아이콘 6개 중 하나를 선택할 수 있습니다.
- 패널에는 팬별 RPM과 속도 범위, CPU·GPU·메모리·디스크 사용량, 최근 10분간의 온도 그래프가 표시됩니다.
- macOS 14 이상에서는 데스크탑 위젯으로 팬 속도, CPU 온도, 제어 모드를 확인할 수 있습니다.
- 자동 모드, 고정 RPM, 저소음·균형·성능·최대 냉각 프리셋을 지원합니다. 프리셋마다 팬 곡선을 편집하고 기준 온도를 선택할 수 있습니다.
- 고온 알림의 기준 온도는 60~105°C로 설정할 수 있으며 기본값은 90°C입니다.
- 온도, 팬 속도, 제어 모드를 2~60초 간격으로 CSV에 기록할 수 있습니다.
- 터미널과 Raycast에서 `fanbar` 명령줄 도구로 상태를 확인하고 모드를 변경할 수 있습니다.

## 안전성

온도와 팬 속도를 확인하는 데는 보조 프로그램이 필요하지 않습니다. 수동 제어는 서명된 보조 프로그램을 사용자가 승인한 뒤에만 활성화됩니다. 보조 프로그램은 팬 상태 읽기, 허용 범위 내의 목표 속도 설정, 자동 제어 복원만 수행합니다.

프리셋 사용 시간이 끝나거나 앱 종료, 연결 끊김, 서비스 오류가 발생하면 macOS 자동 제어로 복귀를 시도합니다. [보조 프로그램의 권한과 제한 사항(영어)](https://getfanbar.com/is-fanbar-safe)

## 다운로드 및 설치

[최신 릴리스](https://github.com/helson-lin/FanBar/releases/latest)에서 Apple 공증을 받은 DMG를 다운로드하거나 Homebrew로 설치하세요.

```sh
brew tap helson-lin/fanbar https://github.com/helson-lin/FanBar.git
brew install --cask helson-lin/fanbar/fanbar
```

DMG로 설치한 경우 FanBar를 종료하고 기존 /Applications/FanBar.app을 휴지통으로 옮긴 후 Homebrew로 설치하세요.

[설정 및 사용 안내](https://getfanbar.com/ko/guide) · [한국어 README](https://github.com/helson-lin/FanBar/blob/main/README.ko.md) · [릴리스 노트(영어)](https://getfanbar.com/releases) · [소스 코드 및 GPL-3.0 라이선스](https://github.com/helson-lin/FanBar)
