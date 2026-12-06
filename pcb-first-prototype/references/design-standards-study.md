# 七份硬件设计资料的学习入口

用户提供的 PCB 规范、器件选型和原理图规范、两份评审清单、2024 年降额规范及 2005 年艾默生旧降额规范，已在 `D:\Codex\Projects\硬件设计规范学习` 建立只读原件归档和学习包。

- 快速检索：`D:\Codex\Projects\硬件设计规范学习\index.html`。
- 跨文档判断：`D:\Codex\Projects\硬件设计规范学习\reports\深度学习报告.md`。
- 结构化规则：`D:\Codex\Projects\硬件设计规范学习\reports\规则库.json`，逐条有来源、适用范围、验证方式和“直接采用/条件采用/待核实”状态。
- 规则冲突：`D:\Codex\Projects\硬件设计规范学习\reports\冲突与待核实事项.md`。
- 专题报告：`analysis\pcb-analysis.md`、`schematic-selection-analysis.md`、`derating-analysis.md`、`legacy-derating-analysis.md`、`embedded-materials.md`。
- 原件核对：`source` 与 `rendered\D01.pdf` 至 `D07.pdf`；`manifest.json` 有 SHA-256。嵌入资料单独看 `embedded-materials.md`，不能并入主文档正式版本。

新项目从电源树及正常/启动/待机/重复峰值/故障工况出发，结合准确料号、网络、封装、板厂工艺与产品适用标准挑选条目。对 PCB 的回流、最窄段和过孔瓶颈，原理图的上/掉电倒灌与保护路径，以及器件实际波形、温升和寿命分别留证。ERC/DRC、计算、人工评审和样机实测各有边界。

尤其不要自动沿用：D02 反向的三极管电流不等式；D03 固定的 I²C 器件数和 USB 接地串磁珠；D01/D04 不一致的过孔、线宽及 V-CUT 数值；D06 缺百分号的电容条目、矛盾的超级电容温度、固定 PCB 散热比例；D07 的旧公式和 A/B、I/II 分档。先回到原页、当前厂商资料和本项目条件。历史企业禁用物料与寿命要求还需确认当前正式版本。

现有 TP1212 Layout6 未因此自动通过七份规范。继续改板时遵守原项目已确认几何、电气和“看实际 PCB 后才出新版制板包”的流程。
