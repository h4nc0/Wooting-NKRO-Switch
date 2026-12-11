# Wooting NKRO Switch — 우팅 키보드 무한 동시 입력 전환

우팅 80HE(Wooting 80HE)의 **무한 동시 입력(NKRO)**과 **호환 모드(6KRO)**를 윈도우 시스템 트레이나 단축키로 전환할 수 있습니다. 우팅 유틸리티(Wootility)에서 처음 한 번 보정하면 이후에는 Wootility를 닫은 상태에서도 현재 모드를 확인하고 변경할 수 있습니다.

[Windows x64 설치 파일](https://github.com/h4nc0/Wooting-NKRO-Switch/releases/download/v2.1.1-beta/Wooting-NKRO-Switch-2.1.1-beta-x64.msi) · [릴리스 및 SHA-256 확인](https://github.com/h4nc0/Wooting-NKRO-Switch/releases/tag/v2.1.1-beta) · [English](README.md)

<img src="tray-modes.png" alt="우팅 80HE의 녹색 NKRO 아이콘과 주황색 호환 모드 6KRO 아이콘" width="580">

Wooting과 별개로 개발한 비공식 **2.1.1 베타** 버전입니다. 설치 파일에는 디지털 서명이 없습니다.

## 윈도우 10·11 설치 방법 (x64)

1. Windows 10 또는 11 x64, .NET Framework 4.8, 호환되는 Wooting 키보드가 필요합니다. 80HE를 기준으로 제작했으며 모델과 펌웨어에 따라 지원 여부가 다릅니다.
2. 기존 휴대용 버전을 사용한다면 **Start in the tray when I sign in**을 해제한 뒤 알림 영역 메뉴에서 **Exit**를 선택합니다.
3. 릴리스의 **Assets**에서 MSI 파일과 `SHA256SUMS.txt`를 받습니다. 설치 파일은 디지털 서명이 없습니다. 다운로드 폴더에서 PowerShell을 열고 아래 명령으로 확인한 해시 전체를 대조합니다. 설치가 차단되면 보안 설정을 변경하지 말고 관리자에게 문의합니다.

```powershell
Get-FileHash .\Wooting-NKRO-Switch-2.1.1-beta-x64.msi -Algorithm SHA256
```

4. MSI 파일을 두 번 클릭하고 **Install**을 선택합니다. 현재 사용자 계정의 `%LOCALAPPDATA%\NKRO\`에 설치됩니다. 시작 메뉴에서 **Wooting NKRO Switch**를 실행합니다. 다운로드 폴더의 파일은 삭제하지 않습니다.

## 우팅 키보드 호환 모드 켜기와 끄기

1. USB로 키보드를 연결하고 대상 키보드를 선택합니다. 목록에 없으면 **Refresh**를 누릅니다.
2. [Wootility](https://wootility.io/)에서 같은 키보드를 연 뒤 유틸리티에서 **Calibrate**를 누릅니다. 화면에 나타나는 두 단계의 지시에 따라 설정을 변경합니다. **Compatibility Mode를 켜면 NKRO가 꺼지고, 끄면 NKRO가 켜집니다.** 매번 키보드가 다시 연결되고 표시가 바뀔 때까지 기다립니다.
3. 보정이 완료되면 Wootility를 닫습니다. 유틸리티 또는 알림 영역 메뉴에서 **NKRO ON**이나 **NKRO OFF**를 선택합니다. 전환 중에는 입력이 잠시 끊길 수 있습니다.
4. 로그인할 때 자동으로 실행하려면 **Start in the tray when I sign in**을 선택합니다. **Hide to tray**는 창을 숨기고 **Exit**는 프로그램을 종료합니다.

| 아이콘 | 상태 |
| --- | --- |
| 녹색 NKRO | NKRO 켜짐 |
| 주황색 6KRO | 호환 모드 켜짐 |
| 회색 NKRO | 상태 확인 불가. 연결 및 보정 여부를 확인합니다. |

### Fn + F10 단축키로 NKRO 전환하기

Wootility에서 Fn 레이어를 열고 **F10** 키에 **F24**를 지정합니다. Wootility를 닫고 Wooting NKRO Switch가 실행 중인 상태에서 **Fn + F10**을 누릅니다. 키보드가 다시 연결되면 트레이 아이콘이 바뀝니다. 유틸리티는 F24 신호를 인식하므로 다른 키에 F24를 지정해도 됩니다. 단축키가 작동하지 않으면 다른 프로그램이 F24를 사용 중인지 확인합니다.

## 문제 해결과 제거

- 키보드가 인식되지 않으면 USB 연결을 확인하고 **Refresh**를 누릅니다. 전환이 비활성화되면 Wootility에서 설정을 확인하고 다시 보정합니다. 지원하지 않는 경우 Wootility에서 직접 설정합니다.
- 보정을 중단했다면 현재 모드를 Wootility에서 확인합니다. **Copy diagnostics**로 복사한 내용을 공개하기 전에 기기 식별 정보와 개인정보를 확인합니다.
- 업데이트하거나 제거하기 전에 알림 영역 메뉴에서 **Exit**를 선택합니다. Windows 설정의 **앱**에서 **Wooting NKRO Switch**를 찾아 제거합니다. 키보드 설정과 `%LOCALAPPDATA%\Wooting-NKRO-Switch\v2`의 보정 정보는 유지됩니다.
