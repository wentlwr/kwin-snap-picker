# KWin SnapPicker

一个面向 **KDE Plasma 6 / KWin 6** 的窗口分屏脚本：把窗口拖到屏幕边缘后，用实时窗口缩略图点选其他窗口，直接拼出两屏、三屏或四屏布局。

> 项目名：KWin SnapPicker  
> 脚本 ID：`portraitvsnap_splitter_v10`  
> 当前版本：5.4  
> KWin 设置中显示的脚本名称：`Portrait & Side Snap Thumbnails`

## 主要特性

- **用缩略图选窗**：拖动窗口到边缘后，直接在一个面板里点选其他窗口的实时预览，不需要在堆叠的窗口里找目标。
- **竖屏指针三分区**：松手时鼠标在左侧 1/3、右侧 1/3 或中间 1/3，分别触发左分屏、右分屏或上下分屏。
- **竖屏两屏 / 三屏 / 2×2 四屏**：上下分屏时可在选择器顶部切换分屏数量；三屏为三行，四屏为四象限。
- **横屏两屏 / 三屏 / 四列**：横向屏幕从左右边缘拖入，最多支持四个等宽竖列。
- **关闭后自动重排**：已完成的三屏或四屏布局中关闭一个窗口，剩余窗口会沿原排列轴重新等分整个屏幕，支持 4→3→2 连续重排。
- **最大化首窗自动收起选择器**：选择器打开时最大化首窗，选择器会关闭，首窗保持最大化。
- **安全取消**：还没放入额外窗口时取消会还原首窗；已经放入窗口时取消则保留已放窗口。
- **多显示器与面板避让**：作用于松手时鼠标所在的输出，使用 `MaximizeArea` 可用区域，避开面板和停靠栏。
- **无需配置**：没有设置界面，也不需要快捷键，全部由拖拽触发。

## 环境要求

- KDE Plasma 6 / KWin 6。
- 已在 CachyOS、Plasma 6.8.4、KWin 6.8.4、Wayland 会话下验证。
- X11 会话未测试。
- 安装和启用命令需要 Plasma 自带的 `kwriteconfig6`、`qdbus6`，以及 `git`（从 GitHub 获取代码时使用）。

## 安装

### 克隆仓库并启用

```bash
mkdir -p ~/.local/share/kwin/scripts
git clone https://github.com/wentlwr/kwin-snap-picker.git \
  ~/.local/share/kwin/scripts/portraitvsnap_splitter_v10

kwriteconfig6 --file kwinrc --group Plugins --key portraitvsnap_splitter_v10Enabled true
kwriteconfig6 --file kwinrc --group Windows --key ElectricBorderTiling false
qdbus6 org.kde.KWin /KWin reconfigure
```

建议关闭 KWin 自带的左右边缘平铺（`ElectricBorderTiling`），否则系统平铺和本脚本可能会同时响应同一组边缘手势。

检查脚本是否已被 KWin 加载：

```bash
qdbus6 org.kde.KWin /Scripting \
  org.kde.kwin.Scripting.isScriptLoaded portraitvsnap_splitter_v10
```

如果输出 `true`，说明已经加载。没有立即生效时，可以打开“系统设置 → 窗口管理 → KWin 脚本”，确认对应项目已启用，或者注销并重新登录一次。

> 脚本目录名建议保持为 `portraitvsnap_splitter_v10`，与脚本 ID 一致，便于识别和后续更新。

### 通过系统设置启用

1. 把仓库克隆到 `~/.local/share/kwin/scripts/portraitvsnap_splitter_v10`；
2. 打开“系统设置 → 窗口管理 → KWin 脚本”；
3. 启用 **Portrait & Side Snap Thumbnails**；
4. 在 KWin 设置中关闭左右边缘平铺（Electric Border Tiling）；
5. 如果未立即生效，注销并重新登录。

## 使用说明

### 竖屏（高 > 宽）

竖屏以松手时的**鼠标指针 x 坐标**把可用区域宽度分成三份。仍然需要先命中某个边缘：

- 鼠标指针进入边缘 32 像素范围，或窗口边框进入边缘 32 像素范围（左右边框允许窗口越界 200 像素）；
- 命中任一边缘后，再按下面的规则决定分屏方向：

| 松手时鼠标位置                 | 结果                                                       |
| ------------------------------ | ---------------------------------------------------------- |
| 左侧 1/3                       | 左右分屏，首窗占左半屏，选择器在右半屏                     |
| 右侧 1/3                       | 左右分屏，首窗占右半屏，选择器在左半屏                     |
| 中间 1/3，且命中顶部或底部边缘 | 上下分屏，首窗贴住拖入的一边，可选择两屏 / 三屏 / 2×2 四屏 |
| 中间 1/3，但只命中左/右边缘    | 不吸附                                                     |

例如可用区域宽 1440 像素时：`x < 480` 属于左侧，`x >= 960` 属于右侧，其余属于中间。左右两屏不显示分屏数量按钮，点击一个缩略图即可填满另一半。

**竖屏上下三屏：**

- 拖到顶部：首窗占上方 1/3 → 选择中间 1/3 → 选择下方 1/3。
- 拖到底部：首窗占下方 1/3 → 选择中间 1/3 → 选择上方 1/3。

**竖屏 2×2 四屏：**

首窗所在的行由拖到顶部还是底部决定；列由松手时指针位于屏幕左半边还是右半边决定（正中线按左列处理）。随后按下面顺序填充：

| 拖入位置 | 首窗象限 | 后续填充顺序       |
| -------- | -------- | ------------------ |
| 顶部偏左 | 左上     | 右上 → 左下 → 右下 |
| 顶部偏右 | 右上     | 左上 → 左下 → 右下 |
| 底部偏左 | 左下     | 右下 → 左上 → 右上 |
| 底部偏右 | 右下     | 左下 → 左上 → 右上 |

### 横屏（宽 > 高）

- 把窗口拖到最左端或最右端即可触发左右分屏。
- 会参考拖动起点到终点的总位移：宽窗口明显纵向拖动时，不会因为窗口边框擦到左右边缘而被误判成左右分屏；鼠标指针进入最左/最右 32 像素范围时，仍优先触发左右分屏。
- 选择器顶部可以切换两屏、三屏或四屏，默认两屏。
- 三屏为三列，四屏为**四个等宽竖列**；首窗贴住拖入的一边，其余列从拖入端向内依次填充。
- 横屏顶部仍然保留 KWin 自带的窗口最大化行为，不提供上下分屏。

### 选择器操作

- 选择器顶部右侧有「两屏」「三屏」「四屏」按钮，默认选中两屏。
- 分屏数量只能在**放入第一个额外窗口之前**切换；放入第一个窗口后按钮变灰并锁定，避免布局在中途改变。
- 点击任意缩略图，把该窗口填入当前槽位。
- 每放入一个窗口，选择器会自动移动到剩余槽位上方，不遮挡已经放好的窗口。
- 也可以使用键盘：`2` / `3` / `4` 切换分屏数量（未锁定时），`Enter` 选择第一个候选窗口，`Esc` 取消。
- 可选择的窗口包括普通窗口和最小化窗口；首窗、已经放入的窗口、隐藏窗口、其他桌面的窗口以及脚本自身不会出现在候选列表中。
- 没有候选窗口时显示空状态，不会卡住。

**取消与留空规则：**

- 两屏：关闭选择器后，首窗保持半屏，其余区域空着。
- 三屏 / 四屏，尚未放入额外窗口：把首窗还原成半屏后关闭选择器。
- 三屏 / 四屏，已经放入至少一个窗口：保留已放入的窗口，剩余槽位留空。
- 按 `Esc`、点击「取消」、点击选择器空白处、选择器失去焦点，或者开始拖动新窗口，都会结束当前选择器，并按上述规则处理首窗。

**特殊窗口行为：**

- 选择器打开期间最大化首窗：选择器立即收起，首窗保持最大化，不会还原成半屏。
- 已放入的窗口被关闭：它的槽位退回待选状态，选择器会重新移动到该槽位，已关闭的窗口不会再次出现在候选列表中。
- 首窗在选择过程中被关闭：选择器直接关闭。

### 完成分屏后关闭窗口

- 已完成的三屏或四屏布局会被记录为一个分屏组。
- 关闭组内任意一个窗口后，其余窗口会沿原排列轴重新等分整个屏幕，并保持原有顺序：
  - 横排：4 列 → 3 列 → 2 列；
  - 竖排：4 行 → 3 行 → 2 行；
  - 竖屏 2×2 四屏关闭一个窗口后，先变成三行，再关闭一个变成两行。
- 只剩一个窗口时不会自动最大化，窗口保持原来所在区域的大小。
- 拖动组内任意窗口，或者把该窗口重新拖入一次新的分屏，原来的分屏组会自动解散，后续关闭窗口不会再触发旧组的重排。

## 截图

**竖屏**

![竖屏演示 1](docs/screenshots/portrait-1.png)

![竖屏演示 2](docs/screenshots/portrait-2.png)

![竖屏演示 3](docs/screenshots/portrait-3.png)

![竖屏演示 4](docs/screenshots/portrait-4.png)

**横屏**

![横屏演示 1](docs/screenshots/landscape-1.png)

![横屏演示 2](docs/screenshots/landscape-2.png)

![横屏演示 3](docs/screenshots/landscape-3.png)

## 分屏几何

- 使用 `Workspace.clientArea(Workspace.MaximizeArea, output, Workspace.currentDesktop)` 获取可用区域，会自动避开面板和停靠栏；区域无效时回退到输出的完整几何区域。
- 两屏使用整数二等分；三屏为三个整数段，余数放入中间段；四列/四行按整数四分点切分，所有槽位无缝衔接且不超出屏幕。
- 竖屏 2×2 四屏把可用区域先上下二等分、再各左右二等分。
- 示例：
  - 竖屏 1440×2560：三行高度为 `853 / 854 / 853`，四象限每块为 `720×1280`。
  - 横屏 2560×1440：三列宽度为 `853 / 854 / 853`，四列每块为 `640×1440`。

## 文件结构

```text
.
├── metadata.json                # KWin 脚本元数据（ID、显示名、版本、许可证）
└── contents
    ├── code
    │   └── snap.mjs             # 边缘判定、区间切分和槽位几何
    └── ui
        └── main.qml             # 拖拽监听、选择器状态机、自动重排
```

仓库根目录本身就是一个可用的 KWin 脚本目录，不需要构建步骤。

## 更新

```bash
git -C ~/.local/share/kwin/scripts/portraitvsnap_splitter_v10 pull
```

更新了 QML 代码后，建议注销并重新登录 KDE。KWin 会按 QML URL 缓存脚本，热重载同一个脚本目录可能保留旧状态。

## 卸载

```bash
kwriteconfig6 --file kwinrc --group Plugins --key portraitvsnap_splitter_v10Enabled false
qdbus6 org.kde.KWin /KWin reconfigure
rm -rf ~/.local/share/kwin/scripts/portraitvsnap_splitter_v10
```

如果希望恢复 KWin 自带的左右边缘平铺：

```bash
kwriteconfig6 --file kwinrc --group Windows --key ElectricBorderTiling true
qdbus6 org.kde.KWin /KWin reconfigure
```

## 故障排查

- **拖动了窗口但没有吸附**：确认窗口是普通窗口且可移动、可调整大小；竖屏必须命中边缘，且鼠标在中间 1/3 时还需要碰到顶部或底部边缘。

- **选择器出现但没有候选窗口**：当前桌面至少需要一个其他普通窗口；首窗自己和已经放入的窗口不会重复出现。

- **左右边缘同时触发系统平铺**：关闭 KWin 的 `ElectricBorderTiling`，然后执行 `qdbus6 org.kde.KWin /KWin reconfigure`。

- **脚本没有加载**：确认目录位于 `~/.local/share/kwin/scripts/portraitvsnap_splitter_v10`，并检查：

  ```bash
  qdbus6 org.kde.KWin /Scripting \
    org.kde.kwin.Scripting.isScriptLoaded portraitvsnap_splitter_v10
  ```

  输出不是 `true` 时，重新登录再试。

- **日志排查**：脚本的日志前缀为 `PortraitSnapThumb`，可以查看当前 KWin 会话日志：

  ```bash
  journalctl --user -f | grep PortraitSnapThumb
  ```

- **日志里出现旧版本的 ReferenceError**：同一个 KWin 会话里热切换脚本版本时，旧脚本的窗口信号闭包可能仍有残留。停用旧 ID、删除旧目录后注销重新登录即可。

## 许可证

GPL-3.0（见 `metadata.json`）。
