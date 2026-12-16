# ADR-002: 렌더러 — Compatibility(OpenGL 3.3) + 직교 아이소메트릭 카메라

- 상태: 승인 (2026-12-16)

## 배경
학교 PC·보급형 노트북은 내장 GPU가 많고 Vulkan 드라이버가 불안정한 경우가 있다. Forward+는 Vulkan/D3D12가 필요하다.

## 결정
- `rendering/renderer/rendering_method = "gl_compatibility"` (데스크톱·모바일 모두)
- 카메라는 직교 투영(Orthographic), 요(yaw) 45°, 피치 -35°의 아이소메트릭 시점. Q/E로 90°씩 회전, 휠로 줌.
- ~~그림자는 방향광 1개, 그림자 거리 제한.~~ → ADR-006으로 대체(그림자 끔, 바닥 원판 그림자). 포스트 프로세싱 미사용.

## 결과
- 내장 GPU, 원격 데스크톱, 가상머신에서도 실행 가능성이 높다.
- Xvfb + Mesa(llvmpipe) 소프트웨어 렌더링에서도 동작하므로 이 작업 환경에서 화면 캡처로 실행 검증이 가능하다.
- 고급 효과(SDFGI, 볼류메트릭 안개)는 사용하지 않는다.
