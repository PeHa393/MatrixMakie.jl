---
name: operational-plan
description: 编写、审查、执行 Markdown 实施计划或保存会话交接。适用于按计划开发、恢复进度、调查停点和落实裁决，包括已关联计划的“继续上次排查”。无关开发或单纯架构讨论无需调用。
---

# 实操计划书 V2.2

遵守本轮授权。“只读”“只写计划”和指定停点按原范围执行。规划者给出可行路线与判据，区分硬约束和建议。执行者可在授权内改进、纠错和补验，保留失败证据。

**G7 主动求证与澄清**　任何角色遇疑先查相关资料。合理核查后仍缺影响目标、正确性、验收、成本或权限的事实，直接问用户，说明已查内容和影响。勿猜测或无限重试。只暂停受影响部分，等价实现自行选择。

## 按需读取，任务变化时补读

- 起草或修订 → [规划](references/01-planning.md)
- 复杂依赖 → [YAML 声明与核验](references/06-dependencies.md)
- 开始或恢复 → [执行](references/02-execution.md)
- 记录或交接 → [进度](references/03-progress.md)
- 异常、停点或裁决 → [问题](references/04-issue-resolution.md)
- 复核 → [审查](references/05-review.md)

## 最小交付

默认单份 Markdown，按复杂度自选轻量交接、标准实施或完整项目。保留旧结构与历史。写清目标、可靠进度、下一步、约束和验收或停点。分阶段时每个 Phase 开头写局部冷启动。重要问题串起尝试、决定、复验和返回点。

文首可注“用 `$operational-plan` 或读项目内 `.agents/skills/operational-plan/SKILL.md`。均不可用就按正文核验，查不清直接问用户。”
