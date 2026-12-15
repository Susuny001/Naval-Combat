# 潮汐战线 · Tidefront

两方实时海岛策略游戏。Godot 4.7.2 原生 3D 沙盘、动态海面、分档细节的港口与舰船，含原创配乐和音效。单人对局离线运行；联机由一个 Node 20 实例同步。浏览器和 Android 共用 `game/` 下的场景、输入、战斗和网络代码，不是 WebView。网页版只让 HTML 启动 WebAssembly、显示加载进度和挂载画布，不用 DOM 画游戏界面。

## 直接用 Trae 部署

- 在仓库根目录部署 **Node.js 20** 服务，安装 `npm ci`，启动 `npm start`。不需要在 Trae 上安装 Godot、Android SDK 或前端构建工具。不要把它设成只发布静态目录的项目。
- 只开一个常驻实例，平台注入 `PORT`，服务监听 `0.0.0.0`。绑定 `https://hzgame.traesite.cn`，把根路径、`/play` 的 WebSocket Upgrade 和 `/health` 都交给同一进程。代理若改变 Host，设置 `PUBLIC_ORIGIN=https://hzgame.traesite.cn`。
- **在开放注册前选定持久存储**。推荐把游戏专用 PostgreSQL 连接地址写入 Trae 密钥 `NAVAL_DATABASE_URL`。只用这个变量，不读取通用 `DATABASE_URL`。也可不设连接地址而把 `DATA_DIR` 指向持久盘。缺省写入 `server/data`，临时磁盘重建会丢失。数据库保存账号、共享海图及最近 50 场结算回放，不参与每帧同步。详见 [服务说明](SERVER.md)。
- 健康检查应返回 `{"ok":true}`。空存储不会创建测试账号，首个注册者 ID 为 1。安卓包固定连接 `wss://hzgame.traesite.cn/play`，域名与证书必须先就绪。桌面、手机浏览器都使用当前站点的同源通道。
- `web/` 已带完整引擎导出。浏览器从 `assets/` 并行读取小块，校验每块和完整文件后交给原生 Godot；丢失或中断只重试对应的小块，不重新下载整副海域。不要漏掉 `web/assets/`、`assets-manifest.json` 和 `boot.mjs`。Node 保留旧 `/index.wasm`、`/index.pck` 路径，不支持双击 HTML 文件启动。

## 操作

1. 单人出击或联机大厅 → 注册/登录 → 创建房间，可设口令。来宾从大厅加入后立即开局。房主的海图和规则对双方生效。若浏览器只有纵向空间，请横屏。
2. 右下与左上三角主港对峙。招募巡卫、飞鱼或潮炮，新舰自动进入选中编队。再点海面移动或点据点占领、进攻。巡卫均衡、飞鱼抢点、潮炮溅射会误伤队友。
3. 单击选舰，按住 Shift 加选或拖框，双击选同类，Tab 全选，X 取消，F 开关框选，1/2/3 招募。右键单击或回车按当前光标下令。舰船和据点重叠时只选菜单中的一个，不会同时生效。左侧航图可跳转到任一区域。
4. **桌面**：WASD 或中键拖平移；向光标处滚轮放大；按住 Q / E 或上下箭头连续抬降，右键纵拖也可抬降。空格返回全图。**手机网页 / APK**：单指拖平移，双指同时下拉放低视角、上推回俯视；两指张合围绕指间中心缩放。两种双指手势各自锁定，不会发出行军命令。俯角 83° 到约 13°，最近能放大到约 1.2 米的视野，并可继续平移。单机和回放支持倍速。
5. 占岛必须有舰船驻守边缘。争夺中双方各自计时，撤走或阵亡的一方进度归零。占营后选突击、均衡或封锁敌军的壁垒；不选择则自动均衡。摧毁敌方主港即胜。每 30 秒补给 12,000，持有据点可增收。
6. 海图工坊以半格吸附，最多放 15 个营地和烽火台。保存本机、单人试航或登录后发布；共享海图可在大厅选用，然后单人出击或开房。沙盘规则页按类别调整 72 项参数。

## 玩法与取舍

- 以修订版 13×13 为准。两座直角边约 1.414 m 的三角主港、五座直径 1 m 的中立圆营、四座反对角烽火台。舰船有体积，A* 按阵营避开实心障碍，行进中相互推开，接触驻守而不是穿入建筑。
- 默认按快节奏内测平衡：主港 9,500、烽火台 4,200 耐久；夺营 12 s、夺烽火台 16 s。初始 50,000 金币，夺营奖励 10,000，烽火台奖励 30,000。主港直接占领时间设为 0 表示只可摧毁。具体默认值、上下限和步长见 [rules.gd](game/rules.gd)。
- 服务器以 10 Hz 排序广播命令。客户端用毫米和固定步长独立模拟，重连补齐丢失帧；双方上报同一胜者才保存回放。适合熟人内测，不是服务器独立计算、防作弊的排位系统。断连超过 120 秒、主动退出、对局超时或服务器重启不结算。联机菜单不暂停战局。

## 从源工程重建

安装 Godot 4.7.2 和相同版本官方导出模板，打开 `game/project.godot`。命令行从仓库根目录运行：

```sh
godot --headless --path game --import
godot --headless --path game --export-release Web "$PWD/web/index.html"
node tools/pack-web.mjs
godot --headless --path game --export-debug Android "$PWD/Tidefront-debug.apk"
```

Android 预设为原生 ARM64、横屏、有网络权限，包名 `cn.traesite.hzgame`。在编辑器设置中配置本机 Android SDK 与 JDK；上述是内测签名，不用于商店发布。生产签名另管，不提交任何密钥。Web 单线程，要求 WebGL 2。修改域名后须同步更新 `game/helm.gd` 中的 HOST 并重新导出 APK。

## 验证

```sh
npm ci
npm test
godot --headless --path game --import
godot --headless --path game --script ../tests/rules.gd
godot --headless --path game --script ../tests/controls.gd
bash tests/net.sh
```

`tests/net.sh` 从临时工程和干净账号存储拉起两份 Godot 客户端，检查口令房、指令同步、掉线续接。使用原生 Godot 可执行文件和空闲的本机 37123 端口。要录制可复查的单机对局，请在有图形显示的桌面运行：

```sh
godot --path game --script ../tests/movie.gd --write-movie "$PWD/match.avi" --fixed-fps 24
```

测试脚本操控镜头、招募、行军和建营，伤害与占领由实战规则计算，不注入战果。画面取决于渲染设备；软件渲染录制的固定帧率不是设备性能数据。

## 资源与许可

0.11.0 可见素材重建、几何预算和同机位复核方法见 [美术与验证](ART.md)。

3D 几何、海面着色、图标、HUD 与交互源文件位于 `game/`。音频可从 `tools/score.py` 重制（Python、NumPy、SciPy、FFmpeg）。[Godot 与其第三方许可](game/art/engine-licenses.txt)；[Noto CJK 子集字体许可](game/art/OFL.txt)。游戏中也可从舰长手册查看。
