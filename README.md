# hagioCalender

삼성 캘린더 스타일의 월간 캘린더 앱 (Flutter, iOS·Android)

## 폴더 구조

```
lib/
  main.dart                    앱 시작, 테마(다크/라이트 자동), 한국어 설정
  theme.dart                   삼성 캘린더 색상표
  utils.dart                   날짜·시간 함수
  models/event.dart            일정 데이터
  providers/calendar_provider.dart  상태 관리(Provider + ChangeNotifier)
  services/csv_importer.dart   구글 캘린더 형식 CSV 읽기 (UTF-8 / EUC-KR 자동)
  services/storage.dart        휴대폰 내부 JSON 저장
  services/holidays.dart       공휴일
  widgets/month_grid.dart      월 달력(여러 날 일정 막대, +N)
  screens/month_screen.dart    메인 화면 + 삼선 메뉴
  screens/day_detail.dart      날짜 누르면 뜨는 하루 일정 카드
  screens/event_edit_screen.dart  일정 추가·수정·삭제
  screens/search_screen.dart   검색
.github/workflows/build.yml    GitHub Actions 빌드
```

## GitHub에서 빌드하기

1. 이 폴더 전체를 GitHub 저장소의 main 브랜치에 올립니다.
2. Actions 탭 → **Build hagioCalender** 가 자동 실행됩니다. (수동 실행: Run workflow)
3. 완료 후 Artifacts에서 받기
   - `hagioCalender-android` → app-release.apk
   - `hagioCalender-ios-unsigned` → 서명 없는 IPA (사이드로딩용)

android/ios 폴더는 워크플로가 `flutter create`로 자동 생성합니다.

## 사용법

- 위아래로 밀면 이전/다음 달
- 제목(12월)을 누르면 년·월 선택
- 오른쪽 위 날짜 아이콘: 오늘로 이동
- 날짜를 누르면 하루 일정 카드 → 좌우로 넘기면 다른 날
- 일정 누르면 수정, 휴지통 아이콘으로 삭제
- 아래 입력칸에 제목을 쓰고 완료 → 선택한 날짜에 종일 일정 추가
- ＋ 버튼 / 연필 아이콘 → 일정 자세히 추가

## 구글 캘린더 동기화 (올해만)

- 위쪽 동기화 아이콘(또는 삼선 메뉴 → 구글 캘린더 동기화)을 누르면 휴대폰에 동기화된 구글 캘린더에서 **올해 일정만** 가져옵니다.
- 처음 누를 때 캘린더 권한을 허용하고, 가져올 캘린더를 고릅니다. (삼선 메뉴 → 동기화할 캘린더 선택에서 바꿀 수 있음)
- 가져온 뒤에는 올해 일정을 모두 지우고 구글 캘린더 내용으로 바꿉니다.
- 앱에서 수정한 내용을 구글 캘린더로 보내지는 않습니다. (읽기 전용)

## ICS 불러오기 (삼선 메뉴)

- PC에서 calendar.google.com → 설정 → 가져오기/내보내기 → **내보내기** → 받은 zip을 휴대폰에 옮겨 그대로 고르면 됩니다. (.ics 하나만 골라도 됨)
- 반복 일정은 날짜별로 펼쳐서 불러옵니다. (내년 말까지)
- 불러올 년도를 체크해서 고릅니다. 기본은 올해 이전 년도만 체크.

## CSV 불러오기 (삼선 메뉴)

- 구글 캘린더 형식: `Subject,Start Date,Start Time,End Date,End Time,All Day Event,Description,Location,Private`
- 확장자가 .txt여도 됩니다. 파일 내용으로 형식을 판단합니다.
- 첫 줄이 헤더여도 되고 없어도 됩니다.
- CSV에 들어 있는 년도의 기존 일정은 모두 지우고 CSV 내용으로 바꿉니다.

## 년도별 데이터 규칙

- 한 년도에는 **구글 동기화 또는 CSV 중 마지막에 불러온 것만** 남습니다.
- 바꿀 때 그 년도에 앱에서 추가·수정한 일정도 함께 지워집니다. (바꾸기 전에 확인 창이 뜸)
- 삼선 메뉴에서 년도별 출처(구글/CSV), 불러온 시각, 개수를 보고 삭제할 수 있습니다.

## 디자인 테마 (삼선 메뉴 → 디자인 테마)

- 바탕: 다크 / 라이트
- 테마 색상 10가지: 기본(삼성), 숲, 바다, 파스텔, 라벤더, 노을, 체리, 민트, 선명, 모노 — 평일·토·일 색과 일정 칩 색이 바뀜
- 사용자 정의: 평일·토요일·일요일 각각 글씨색(기본 32색 또는 RGB 직접), 굵기(보통/진하게), 칸 배경색
- 글씨 크기: 기본 85%, 60~130%

## 화면 이동

- 위아래로 밀기: 이전/다음 달
- 좌우로 밀기: 이전/다음 해 (같은 달)

## 표시 규칙

- CSV·구글 동기화 일정: 초록 칩
- 앱에서 추가하거나 수정한 일정: **노랑 바탕 + 빨간 글씨**
- 공휴일: 빨간 칩, 날짜 숫자 빨간색 (음력 공휴일은 2020~2027년)
