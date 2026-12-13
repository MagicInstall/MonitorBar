//
//  Translations.swift
//  MonitorBar
//
//  六种语言的界面文案。键名按功能分组; 修改时请保持各语言的格式占位符一致。
//

enum Translations {

    static let table: [String: LocalizedText] = [

        // MARK: - settings
        "settings.window.title": LocalizedText(
            zh: "MonitorBar 设置",
            hk: "MonitorBar 設定",
            tw: "MonitorBar 設定",
            en: "MonitorBar Settings",
            ja: "MonitorBar 設定",
            ko: "MonitorBar 설정"
        ),
        "settings.page.general": LocalizedText(
            zh: "通用",
            hk: "一般",
            tw: "一般",
            en: "General",
            ja: "一般",
            ko: "일반"
        ),
        "settings.page.menuBar": LocalizedText(
            zh: "菜单栏",
            hk: "選單列",
            tw: "選單列",
            en: "Menu Bar",
            ja: "メニューバー",
            ko: "메뉴 막대"
        ),
        "settings.page.dashboard": LocalizedText(
            zh: "仪表板",
            hk: "儀表板",
            tw: "儀表板",
            en: "Dashboard",
            ja: "ダッシュボード",
            ko: "대시보드"
        ),
        "settings.page.sensors": LocalizedText(
            zh: "传感器",
            hk: "感測器",
            tw: "感測器",
            en: "Sensors",
            ja: "センサー",
            ko: "센서"
        ),
        "settings.page.about": LocalizedText(
            zh: "关于",
            hk: "關於",
            tw: "關於",
            en: "About",
            ja: "情報",
            ko: "정보"
        ),

        // MARK: - 登录项
        "login.enabled": LocalizedText(
            zh: "已启用",
            hk: "已啟用",
            tw: "已啟用",
            en: "Enabled",
            ja: "有効",
            ko: "활성화됨"
        ),
        "login.requiresApproval": LocalizedText(
            zh: "等待在「系统设置 › 通用 › 登录项」中批准",
            hk: "等待在「系統設定 › 一般 › 登入項目」中批准",
            tw: "等待在「系統設定 › 一般 › 登入項目」中批准",
            en: "Waiting for approval in System Settings › General › Login Items",
            ja: "「システム設定 › 一般 › ログイン項目」での承認待ち",
            ko: "「시스템 설정 › 일반 › 로그인 항목」에서 승인 대기 중"
        ),
        "login.disabled": LocalizedText(
            zh: "未启用",
            hk: "未啟用",
            tw: "未啟用",
            en: "Disabled",
            ja: "無効",
            ko: "비활성화됨"
        ),
        "login.notFound": LocalizedText(
            zh: "尚未注册(请把 App 放到「应用程序」文件夹后重新打开再试)",
            hk: "尚未註冊(請把 App 放到「應用程式」資料夾後重新開啟再試)",
            tw: "尚未註冊(請把 App 放到「應用程式」資料夾後重新開啟再試)",
            en: "Not registered (move MonitorBar to Applications, then reopen it)",
            ja: "未登録です(Appを「アプリケーション」フォルダに移動して開き直してください)",
            ko: "등록되지 않음(MonitorBar를 '응용 프로그램' 폴더로 옮긴 후 다시 열어 주세요)"
        ),
        "login.unknown": LocalizedText(
            zh: "未知状态",
            hk: "未知狀態",
            tw: "未知狀態",
            en: "Unknown",
            ja: "不明な状態",
            ko: "알 수 없는 상태"
        ),

        // MARK: - settings
        "settings.general.sampling": LocalizedText(
            zh: "采样",
            hk: "取樣",
            tw: "取樣",
            en: "Sampling",
            ja: "サンプリング",
            ko: "샘플링"
        ),
        "settings.general.refreshInterval": LocalizedText(
            zh: "刷新间隔",
            hk: "重新整理間隔",
            tw: "重新整理間隔",
            en: "Refresh Interval",
            ja: "更新間隔",
            ko: "새로 고침 간격"
        ),
        "settings.general.secondsFormat": LocalizedText(
            zh: "%.1f 秒",
            hk: "%.1f 秒",
            tw: "%.1f 秒",
            en: "%.1f s",
            ja: "%.1f 秒",
            ko: "%.1f초"
        ),
        "settings.general.startup": LocalizedText(
            zh: "启动",
            hk: "啟動",
            tw: "啟動",
            en: "Startup",
            ja: "起動",
            ko: "시작"
        ),
        "settings.general.launchAtLogin": LocalizedText(
            zh: "开机时自动启动",
            hk: "開機時自動啟動",
            tw: "開機時自動啟動",
            en: "Launch at Login",
            ja: "ログイン時に自動起動",
            ko: "로그인 시 자동 실행"
        ),
        "settings.general.status": LocalizedText(
            zh: "状态:",
            hk: "狀態:",
            tw: "狀態:",
            en: "Status:",
            ja: "状態:",
            ko: "상태:"
        ),
        "settings.general.openLoginItems": LocalizedText(
            zh: "打开登录项设置",
            hk: "開啟登入項目設定",
            tw: "開啟登入項目設定",
            en: "Open Login Items Settings",
            ja: "ログイン項目設定を開く",
            ko: "로그인 항목 설정 열기"
        ),
        "settings.general.loginHelp": LocalizedText(
            zh: "使用 macOS 13 起官方推荐的 SMAppService 注册登录项, 不再需要 Helper App。若未生效, 请把 MonitorBar 放入「应用程序」文件夹后重试。",
            hk: "使用 macOS 13 起官方推薦的 SMAppService 註冊登入項目，不再需要 Helper App。若未生效，請把 MonitorBar 放入「應用程式」資料夾後重試。",
            tw: "使用 macOS 13 起官方推薦的 SMAppService 註冊登入項目，不再需要 Helper App。若未生效，請把 MonitorBar 放入「應用程式」資料夾後重試。",
            en: "Uses SMAppService (recommended since macOS 13) to register the login item, with no helper app. If it doesn't take effect, move MonitorBar into Applications and try again.",
            ja: "macOS 13以降で推奨されるSMAppServiceを使ってログイン項目を登録します。ヘルパーAppは不要です。反映されない場合は、MonitorBarを「アプリケーション」フォルダに移動してから再試行してください。",
            ko: "macOS 13부터 권장되는 SMAppService로 로그인 항목을 등록하며, 도우미 앱이 필요 없습니다. 적용되지 않으면 MonitorBar를 '응용 프로그램' 폴더로 옮긴 후 다시 시도하세요."
        ),
        "settings.general.coresFormat": LocalizedText(
            zh: "%d 核",
            hk: "%d 核",
            tw: "%d 核",
            en: "%d cores",
            ja: "%dコア",
            ko: "%d코어"
        ),
        "settings.general.memoryFormat": LocalizedText(
            zh: "内存 %@",
            hk: "記憶體 %@",
            tw: "記憶體 %@",
            en: "Memory %@",
            ja: "メモリ %@",
            ko: "메모리 %@"
        ),
        "settings.general.smcConnected": LocalizedText(
            zh: "SMC 已连接",
            hk: "SMC 已連接",
            tw: "SMC 已連接",
            en: "SMC Connected",
            ja: "SMC 接続済み",
            ko: "SMC 연결됨"
        ),
        "settings.general.smcUnavailable": LocalizedText(
            zh: "SMC 不可用",
            hk: "SMC 無法使用",
            tw: "SMC 無法使用",
            en: "SMC Unavailable",
            ja: "SMC 利用不可",
            ko: "SMC 사용 불가"
        ),
        "settings.general.sensorCountFormat": LocalizedText(
            zh: "温度传感器 %d 个",
            hk: "溫度感測器 %d 個",
            tw: "溫度感測器 %d 個",
            en: "%d temperature sensors",
            ja: "温度センサー %d個",
            ko: "온도 센서 %d개"
        ),
        "settings.general.units": LocalizedText(
            zh: "单位",
            hk: "單位",
            tw: "單位",
            en: "Units",
            ja: "単位",
            ko: "단위"
        ),
        "settings.general.temperatureUnit": LocalizedText(
            zh: "温度单位",
            hk: "溫度單位",
            tw: "溫度單位",
            en: "Temperature Unit",
            ja: "温度単位",
            ko: "온도 단위"
        ),
        "settings.menuBar.dragToReorder": LocalizedText(
            zh: "拖动调整显示顺序",
            hk: "拖曳調整顯示順序",
            tw: "拖曳調整顯示順序",
            en: "Drag to reorder",
            ja: "ドラッグして表示順を変更",
            ko: "드래그하여 표시 순서 변경"
        ),
        "settings.menuBar.spaceWarning": LocalizedText(
            zh: "菜单栏空间不足时, 系统会自动隐藏部分图标, 建议同时显示不超过 4 项。",
            hk: "選單列空間不足時，系統會自動隱藏部分圖示，建議同時顯示不超過 4 項。",
            tw: "選單列空間不足時，系統會自動隱藏部分圖示，建議同時顯示不超過 4 項。",
            en: "If menu bar space runs out, macOS hides some items automatically. Showing at most 4 items is recommended.",
            ja: "メニューバーの空きが足りないと、システムが一部の項目を自動的に隠します。同時に表示するのは4項目までを推奨します。",
            ko: "메뉴 막대 공간이 부족하면 시스템이 일부 항목을 자동으로 숨깁니다. 동시에 4개 이하로 표시하는 것을 권장합니다."
        ),
        "settings.menuBar.optionHint": LocalizedText(
            zh: "每行右侧可单独设置 隔空 / 图标 / 图表 / 数值。",
            hk: "每行右側可單獨設定 間隔 / 圖示 / 圖表 / 數值。",
            tw: "每行右側可單獨設定 間隔 / 圖示 / 圖表 / 數值。",
            en: "Use the right-side controls to set a gap, icon, chart, or value per row.",
            ja: "各行の右側で間隔 / アイコン / グラフ / 数値を個別に設定できます。",
            ko: "각 행 오른쪽에서 간격/아이콘/차트/값을 개별 설정할 수 있습니다."
        ),
        "settings.menuBar.firstItemHint": LocalizedText(
            zh: "最顶项没有左邻项, 隔空开关会隐藏。",
            hk: "最頂項沒有左鄰項，間隔開關會隱藏。",
            tw: "最頂項沒有左鄰項，間隔開關會隱藏。",
            en: "The top item has no left neighbor, so the gap toggle is hidden.",
            ja: "最上段の項目には左隣がないため、間隔スイッチは表示されません。",
            ko: "맨 위 항목에는 왼쪽 이웃이 없어 간격 스위치가 숨겨집니다."
        ),
        "settings.menuBar.hidden": LocalizedText(
            zh: "未显示 · 拖到上方即启用",
            hk: "未顯示 · 拖到上方即啟用",
            tw: "未顯示 · 拖到上方即啟用",
            en: "Not shown · drag up to enable",
            ja: "非表示 · 上へドラッグで有効化",
            ko: "표시 안 됨 · 위로 드래그하여 활성화"
        ),
        "settings.menuBar.gapHelp": LocalizedText(
            zh: "在菜单栏中该项最前面留出隔空",
            hk: "在選單列中此項最前面留出間隔",
            tw: "在選單列中此項最前面留出間隔",
            en: "Add a gap before this item in the menu bar",
            ja: "メニューバーでこの項目の前に間隔を空ける",
            ko: "메뉴 막대에서 이 항목 앞에 간격 두기"
        ),
        "settings.menuBar.iconHelp": LocalizedText(
            zh: "显示图标",
            hk: "顯示圖示",
            tw: "顯示圖示",
            en: "Show icon",
            ja: "アイコンを表示",
            ko: "아이콘 표시"
        ),
        "settings.menuBar.chartHelp": LocalizedText(
            zh: "显示图表",
            hk: "顯示圖表",
            tw: "顯示圖表",
            en: "Show chart",
            ja: "グラフを表示",
            ko: "차트 표시"
        ),
        "settings.menuBar.chartHelpFormat": LocalizedText(
            zh: "显示 %@ 柱状图",
            hk: "顯示 %@ 柱狀圖",
            tw: "顯示 %@ 柱狀圖",
            en: "Show %@ chart",
            ja: "%@のグラフを表示",
            ko: "%@ 차트 표시"
        ),
        "settings.menuBar.pieHelp": LocalizedText(
            zh: "用方形饼图显示内存构成",
            hk: "用方形圓餅圖顯示記憶體組成",
            tw: "用方形圓餅圖顯示記憶體組成",
            en: "Show memory breakdown as a square pie chart",
            ja: "メモリの内訳を正方形の円グラフで表示",
            ko: "메모리 구성을 사각 파이 차트로 표시"
        ),
        "settings.menuBar.valueHelp": LocalizedText(
            zh: "显示数值",
            hk: "顯示數值",
            tw: "顯示數值",
            en: "Show value",
            ja: "数値を表示",
            ko: "값 표시"
        ),
        "settings.menuBar.dragHelp": LocalizedText(
            zh: "拖动调整顺序",
            hk: "拖曳調整順序",
            tw: "拖曳調整順序",
            en: "Drag to reorder",
            ja: "ドラッグして並べ替え",
            ko: "드래그하여 순서 변경"
        ),
        "settings.dashboard.hint": LocalizedText(
            zh: "点格子开关卡片; 格子里的「整宽 / 半宽」控制宽度; 拖动格子调整顺序。",
            hk: "點格子開關卡片；格子裡的「整寬 / 半寬」控制寬度；拖曳格子調整順序。",
            tw: "點格子開關卡片；格子裡的「整寬 / 半寬」控制寬度；拖曳格子調整順序。",
            en: "Click a tile to toggle its card; use Full/Half to set its width; drag tiles to reorder.",
            ja: "タイルをクリックしてカードを切り替え、「全幅 / 半幅」で幅を選び、ドラッグで並べ替えます。",
            ko: "타일을 클릭해 카드를 켜고 끄며, '전체/절반'으로 너비를 선택하고 드래그해 순서를 바꿉니다."
        ),
        "settings.dashboard.noFans": LocalizedText(
            zh: "本机无风扇",
            hk: "本機無風扇",
            tw: "本機無風扇",
            en: "No fans on this Mac",
            ja: "このMacにはファンがありません",
            ko: "이 Mac에는 팬이 없습니다"
        ),
        "settings.dashboard.unavailable": LocalizedText(
            zh: "本机不可用",
            hk: "本機無法使用",
            tw: "本機無法使用",
            en: "Not available on this Mac",
            ja: "このMacでは利用できません",
            ko: "이 Mac에서 사용할 수 없음"
        ),
        "settings.dashboard.full": LocalizedText(
            zh: "整宽",
            hk: "整寬",
            tw: "整寬",
            en: "Full",
            ja: "全幅",
            ko: "전체"
        ),
        "settings.dashboard.half": LocalizedText(
            zh: "半宽",
            hk: "半寬",
            tw: "半寬",
            en: "Half",
            ja: "半幅",
            ko: "절반"
        ),
        "settings.dashboard.hideHelp": LocalizedText(
            zh: "点击标题可隐藏这张卡片",
            hk: "點擊標題可隱藏這張卡片",
            tw: "點擊標題可隱藏這張卡片",
            en: "Click the title to hide this card",
            ja: "タイトルをクリックするとこのカードを非表示にします",
            ko: "제목을 클릭하면 이 카드를 숨깁니다"
        ),
        "settings.dashboard.showHelp": LocalizedText(
            zh: "点击标题可显示这张卡片",
            hk: "點擊標題可顯示這張卡片",
            tw: "點擊標題可顯示這張卡片",
            en: "Click the title to show this card",
            ja: "タイトルをクリックするとこのカードを表示します",
            ko: "제목을 클릭하면 이 카드를 표시합니다"
        ),
        "settings.panel.cpuCaption": LocalizedText(
            zh: "总占用 · 每核负载",
            hk: "總使用率 · 每核負載",
            tw: "總使用率 · 每核負載",
            en: "Total usage · per-core load",
            ja: "全体使用率 · コア別負荷",
            ko: "전체 사용량 · 코어별 부하"
        ),
        "settings.panel.memoryCaption": LocalizedText(
            zh: "占用 · 压力 · 明细",
            hk: "使用率 · 壓力 · 明細",
            tw: "使用率 · 壓力 · 明細",
            en: "Usage · pressure · details",
            ja: "使用率 · プレッシャー · 詳細",
            ko: "사용량 · 압력 · 세부 정보"
        ),
        "settings.panel.networkCaption": LocalizedText(
            zh: "上下行速率 · 走势",
            hk: "上下行速率 · 走勢",
            tw: "上下行速率 · 走勢",
            en: "Up/down speed · trend",
            ja: "上り/下り速度 · 推移",
            ko: "업로드/다운로드 속도 · 추이"
        ),
        "settings.panel.diskCaption": LocalizedText(
            zh: "读写速率 · 容量",
            hk: "讀寫速率 · 容量",
            tw: "讀寫速率 · 容量",
            en: "Read/write speed · capacity",
            ja: "読み書き速度 · 容量",
            ko: "읽기/쓰기 속도 · 용량"
        ),
        "settings.panel.thermalCaption": LocalizedText(
            zh: "CPU / GPU / 电池",
            hk: "CPU / GPU / 電池",
            tw: "CPU / GPU / 電池",
            en: "CPU / GPU / Battery",
            ja: "CPU / GPU / バッテリー",
            ko: "CPU / GPU / 배터리"
        ),
        "settings.panel.fanCaption": LocalizedText(
            zh: "风扇转速",
            hk: "風扇轉速",
            tw: "風扇轉速",
            en: "Fan speed",
            ja: "ファン回転数",
            ko: "팬 속도"
        ),
        "settings.panel.powerCaption": LocalizedText(
            zh: "整机功耗",
            hk: "整機功耗",
            tw: "整機功耗",
            en: "System power",
            ja: "システム消費電力",
            ko: "시스템 전력"
        ),
        "settings.panel.cpuProcessesCaption": LocalizedText(
            zh: "CPU 占用最高的进程",
            hk: "CPU 佔用最高的處理程序",
            tw: "CPU 佔用最高的處理程序",
            en: "Top processes by CPU",
            ja: "CPU 使用率の高いプロセス",
            ko: "CPU 사용량이 높은 프로세스"
        ),
        "settings.panel.memoryProcessesCaption": LocalizedText(
            zh: "内存占用最高的进程",
            hk: "記憶體佔用最高的處理程序",
            tw: "記憶體佔用最高的處理程序",
            en: "Top processes by memory",
            ja: "メモリ使用量の高いプロセス",
            ko: "메모리 사용량이 높은 프로세스"
        ),
        "settings.sensors.section": LocalizedText(
            zh: "勾选后显示在仪表板中",
            hk: "勾選後顯示在儀表板中",
            tw: "勾選後顯示在儀表板中",
            en: "Checked sensors appear on the dashboard",
            ja: "チェックしたセンサーはダッシュボードに表示されます",
            ko: "선택한 센서가 대시보드에 표시됩니다"
        ),
        "settings.sensors.hidden": LocalizedText(
            zh: "未显示 · 拖到上方即固定",
            hk: "未顯示 · 拖到上方即固定",
            tw: "未顯示 · 拖到上方即固定",
            en: "Not shown · drag up to pin",
            ja: "非表示 · 上へドラッグで固定",
            ko: "표시 안 됨 · 위로 드래그하여 고정"
        ),
        "settings.about.summary": LocalizedText(
            zh: "macOS 菜单栏硬件状态监视器 · Apple Silicon",
            hk: "macOS 選單列硬件狀態監視器 · Apple Silicon",
            tw: "macOS 選單列硬體狀態監視器 · Apple Silicon",
            en: "macOS menu bar hardware monitor · Apple Silicon",
            ja: "macOS メニューバー用ハードウェアモニター · Apple Silicon",
            ko: "macOS 메뉴 막대 하드웨어 모니터 · Apple Silicon"
        ),
        "settings.about.versionFormat": LocalizedText(
            zh: "版本 %@",
            hk: "版本 %@",
            tw: "版本 %@",
            en: "Version %@",
            ja: "バージョン %@",
            ko: "버전 %@"
        ),
        "settings.about.downloading": LocalizedText(
            zh: "正在下载…",
            hk: "正在下載…",
            tw: "正在下載…",
            en: "Downloading…",
            ja: "ダウンロード中…",
            ko: "다운로드 중…"
        ),
        "settings.about.checking": LocalizedText(
            zh: "正在检查…",
            hk: "正在檢查…",
            tw: "正在檢查…",
            en: "Checking…",
            ja: "確認中…",
            ko: "확인 중…"
        ),
        "settings.about.upToDate": LocalizedText(
            zh: "已是最新版本",
            hk: "已是最新版本",
            tw: "已是最新版本",
            en: "You're up to date",
            ja: "最新バージョンです",
            ko: "최신 버전입니다"
        ),
        "settings.about.newVersionFormat": LocalizedText(
            zh: "新版本 %@",
            hk: "新版本 %@",
            tw: "新版本 %@",
            en: "New version %@",
            ja: "新しいバージョン %@",
            ko: "새 버전 %@"
        ),
        "settings.about.newVersionManualFormat": LocalizedText(
            zh: "新版本 %@ · 需手动安装",
            hk: "新版本 %@ · 需手動安裝",
            tw: "新版本 %@ · 需手動安裝",
            en: "New version %@ · manual install required",
            ja: "新しいバージョン %@ · 手動インストールが必要",
            ko: "새 버전 %@ · 수동 설치 필요"
        ),
        "settings.about.restarting": LocalizedText(
            zh: "正在重启…",
            hk: "正在重新啟動…",
            tw: "正在重新啟動…",
            en: "Restarting…",
            ja: "再起動中…",
            ko: "재시작 중…"
        ),
        "settings.about.installerOpened": LocalizedText(
            zh: "安装包已打开",
            hk: "安裝程式已開啟",
            tw: "安裝程式已開啟",
            en: "Installer opened",
            ja: "インストーラを開きました",
            ko: "설치 프로그램이 열렸습니다"
        ),
        "settings.about.versionDownloadedFormat": LocalizedText(
            zh: "版本 %@ 已下载",
            hk: "版本 %@ 已下載",
            tw: "版本 %@ 已下載",
            en: "Version %@ downloaded",
            ja: "バージョン %@ をダウンロード済み",
            ko: "버전 %@ 다운로드됨"
        ),
        "settings.about.updateDownloaded": LocalizedText(
            zh: "更新已下载",
            hk: "更新已下載",
            tw: "更新已下載",
            en: "Update downloaded",
            ja: "アップデートをダウンロード済み",
            ko: "업데이트 다운로드됨"
        ),
        "settings.about.checkingButton": LocalizedText(
            zh: "检查中",
            hk: "檢查中",
            tw: "檢查中",
            en: "Checking",
            ja: "確認中",
            ko: "확인 중"
        ),
        "settings.about.releaseNotes": LocalizedText(
            zh: "说明",
            hk: "說明",
            tw: "說明",
            en: "Release Notes",
            ja: "説明",
            ko: "설명"
        ),
        "settings.about.installUpdate": LocalizedText(
            zh: "安装更新",
            hk: "安裝更新",
            tw: "安裝更新",
            en: "Install Update",
            ja: "アップデートをインストール",
            ko: "업데이트 설치"
        ),
        "settings.about.downloadUpdate": LocalizedText(
            zh: "下载更新",
            hk: "下載更新",
            tw: "下載更新",
            en: "Download Update",
            ja: "アップデートをダウンロード",
            ko: "업데이트 다운로드"
        ),
        "settings.about.restartAndInstall": LocalizedText(
            zh: "重启并安装",
            hk: "重新啟動並安裝",
            tw: "重新啟動並安裝",
            en: "Restart & Install",
            ja: "再起動してインストール",
            ko: "재시작 및 설치"
        ),
        "settings.about.restartingButton": LocalizedText(
            zh: "重启中",
            hk: "重新啟動中",
            tw: "重新啟動中",
            en: "Restarting",
            ja: "再起動中",
            ko: "재시작 중"
        ),
        "settings.about.retry": LocalizedText(
            zh: "重试",
            hk: "重試",
            tw: "重試",
            en: "Retry",
            ja: "再試行",
            ko: "다시 시도"
        ),
        "settings.about.recheck": LocalizedText(
            zh: "重新检查",
            hk: "重新檢查",
            tw: "重新檢查",
            en: "Check Again",
            ja: "再確認",
            ko: "다시 확인"
        ),
        "settings.about.checkForUpdates": LocalizedText(
            zh: "检查更新",
            hk: "檢查更新",
            tw: "檢查更新",
            en: "Check for Updates",
            ja: "アップデートを確認",
            ko: "업데이트 확인"
        ),

        // MARK: - 仪表板
        "dashboard.emptyTitle": LocalizedText(
            zh: "仪表板里没有可显示的卡片",
            hk: "儀表板裡沒有可顯示的卡片",
            tw: "儀表板裡沒有可顯示的卡片",
            en: "No cards to show on the dashboard",
            ja: "ダッシュボードに表示できるカードがありません",
            ko: "대시보드에 표시할 카드가 없습니다"
        ),
        "dashboard.emptyHint": LocalizedText(
            zh: "在「设置 › 仪表板」里勾选要显示的卡片。",
            hk: "在「設定 › 儀表板」裡勾選要顯示的卡片。",
            tw: "在「設定 › 儀表板」裡勾選要顯示的卡片。",
            en: "Turn on cards in Settings › Dashboard.",
            ja: "「設定 › ダッシュボード」で表示するカードを選んでください。",
            ko: "'설정 › 대시보드'에서 표시할 카드를 선택하세요."
        ),
        "dashboard.openSettings": LocalizedText(
            zh: "打开设置",
            hk: "開啟設定",
            tw: "開啟設定",
            en: "Open Settings",
            ja: "設定を開く",
            ko: "설정 열기"
        ),
        "dashboard.detachHelp": LocalizedText(
            zh: "变为独立窗口",
            hk: "變為獨立視窗",
            tw: "變為獨立視窗",
            en: "Open as a separate window",
            ja: "独立したウインドウにする",
            ko: "별도 윈도우로 열기"
        ),
        "dashboard.loadFormat": LocalizedText(
            zh: "负载 %@",
            hk: "負載 %@",
            tw: "負載 %@",
            en: "Load %@",
            ja: "負荷 %@",
            ko: "부하 %@"
        ),
        "dashboard.user": LocalizedText(
            zh: "用户",
            hk: "用戶",
            tw: "使用者",
            en: "User",
            ja: "ユーザ",
            ko: "사용자"
        ),
        "dashboard.system": LocalizedText(
            zh: "系统",
            hk: "系統",
            tw: "系統",
            en: "System",
            ja: "システム",
            ko: "시스템"
        ),
        "dashboard.idle": LocalizedText(
            zh: "空闲",
            hk: "閒置",
            tw: "閒置",
            en: "Idle",
            ja: "アイドル",
            ko: "유휴"
        ),
        "dashboard.pressureFormat": LocalizedText(
            zh: "压力 %@",
            hk: "壓力 %@",
            tw: "壓力 %@",
            en: "Pressure %@",
            ja: "プレッシャー %@",
            ko: "압력 %@"
        ),
        "dashboard.memory": LocalizedText(
            zh: "内存",
            hk: "記憶體",
            tw: "記憶體",
            en: "Memory",
            ja: "メモリ",
            ko: "메모리"
        ),
        "dashboard.appMemory": LocalizedText(
            zh: "应用内存",
            hk: "應用程式記憶體",
            tw: "應用程式記憶體",
            en: "App Memory",
            ja: "Appメモリ",
            ko: "앱 메모리"
        ),
        "dashboard.wiredMemory": LocalizedText(
            zh: "联动内存",
            hk: "聯動記憶體",
            tw: "聯動記憶體",
            en: "Wired Memory",
            ja: "ワイヤードメモリ",
            ko: "와이어드 메모리"
        ),
        "dashboard.compressedMemory": LocalizedText(
            zh: "压缩内存",
            hk: "壓縮記憶體",
            tw: "壓縮記憶體",
            en: "Compressed Memory",
            ja: "圧縮メモリ",
            ko: "압축된 메모리"
        ),
        "dashboard.swap": LocalizedText(
            zh: "交换空间",
            hk: "交換空間",
            tw: "交換空間",
            en: "Swap",
            ja: "スワップ",
            ko: "스왑 공간"
        ),
        "dashboard.network": LocalizedText(
            zh: "网络",
            hk: "網絡",
            tw: "網路",
            en: "Network",
            ja: "ネットワーク",
            ko: "네트워크"
        ),
        "dashboard.download": LocalizedText(
            zh: "下载",
            hk: "下載",
            tw: "下載",
            en: "Download",
            ja: "ダウンロード",
            ko: "다운로드"
        ),
        "dashboard.upload": LocalizedText(
            zh: "上传",
            hk: "上傳",
            tw: "上傳",
            en: "Upload",
            ja: "アップロード",
            ko: "업로드"
        ),
        "dashboard.totalSession": LocalizedText(
            zh: "本次开机累计",
            hk: "本次開機累計",
            tw: "本次開機累計",
            en: "Since Boot",
            ja: "起動後の累計",
            ko: "부팅 후 누적"
        ),
        "dashboard.totalShort": LocalizedText(
            zh: "累计",
            hk: "累計",
            tw: "累計",
            en: "Total",
            ja: "累計",
            ko: "누적"
        ),
        "dashboard.disk": LocalizedText(
            zh: "磁盘",
            hk: "磁碟",
            tw: "磁碟",
            en: "Disk",
            ja: "ディスク",
            ko: "디스크"
        ),
        "dashboard.freeFormat": LocalizedText(
            zh: "可用 %@",
            hk: "可用 %@",
            tw: "可用 %@",
            en: "%@ free",
            ja: "空き %@",
            ko: "사용 가능 %@"
        ),
        "dashboard.read": LocalizedText(
            zh: "读取",
            hk: "讀取",
            tw: "讀取",
            en: "Read",
            ja: "読み取り",
            ko: "읽기"
        ),
        "dashboard.write": LocalizedText(
            zh: "写入",
            hk: "寫入",
            tw: "寫入",
            en: "Write",
            ja: "書き込み",
            ko: "쓰기"
        ),
        "dashboard.capacity": LocalizedText(
            zh: "容量",
            hk: "容量",
            tw: "容量",
            en: "Capacity",
            ja: "容量",
            ko: "용량"
        ),
        "dashboard.temperature": LocalizedText(
            zh: "温度",
            hk: "溫度",
            tw: "溫度",
            en: "Temperature",
            ja: "温度",
            ko: "온도"
        ),
        "dashboard.cpuMax": LocalizedText(
            zh: "CPU 最高",
            hk: "CPU 最高",
            tw: "CPU 最高",
            en: "CPU Max",
            ja: "CPU 最高",
            ko: "CPU 최고"
        ),
        "dashboard.gpuMax": LocalizedText(
            zh: "GPU 最高",
            hk: "GPU 最高",
            tw: "GPU 最高",
            en: "GPU Max",
            ja: "GPU 最高",
            ko: "GPU 최고"
        ),
        "dashboard.battery": LocalizedText(
            zh: "电池",
            hk: "電池",
            tw: "電池",
            en: "Battery",
            ja: "バッテリー",
            ko: "배터리"
        ),
        "dashboard.noPinnedSensors": LocalizedText(
            zh: "点按前往设置 →",
            hk: "按一下前往設定 →",
            tw: "按一下前往設定 →",
            en: "Open Settings →",
            ja: "設定を開く →",
            ko: "설정 열기 →"
        ),
        "dashboard.unavailable": LocalizedText(
            zh: "不可用",
            hk: "無法使用",
            tw: "無法使用",
            en: "N/A",
            ja: "利用不可",
            ko: "사용 불가"
        ),
        "dashboard.fans": LocalizedText(
            zh: "风扇",
            hk: "風扇",
            tw: "風扇",
            en: "Fans",
            ja: "ファン",
            ko: "팬"
        ),
        "dashboard.power": LocalizedText(
            zh: "功耗",
            hk: "功耗",
            tw: "功耗",
            en: "Power",
            ja: "消費電力",
            ko: "전력"
        ),
        "dashboard.systemPower": LocalizedText(
            zh: "整机",
            hk: "整機",
            tw: "整機",
            en: "System",
            ja: "システム",
            ko: "시스템"
        ),
        "dashboard.systemPowerReported": LocalizedText(
            zh: "整机(由 SMC 报告)",
            hk: "整機(由 SMC 報告)",
            tw: "整機(由 SMC 報告)",
            en: "System (reported by SMC)",
            ja: "システム(SMC による報告)",
            ko: "시스템(SMC 보고)"
        ),
        "dashboard.topCPUProcesses": LocalizedText(
            zh: "CPU 进程",
            hk: "CPU 處理程序",
            tw: "CPU 處理程序",
            en: "CPU Processes",
            ja: "CPU プロセス",
            ko: "CPU 프로세스"
        ),
        "dashboard.topMemoryProcesses": LocalizedText(
            zh: "内存进程",
            hk: "記憶體處理程序",
            tw: "記憶體處理程序",
            en: "Memory Processes",
            ja: "メモリプロセス",
            ko: "메모리 프로세스"
        ),
        "dashboard.highestUsage": LocalizedText(
            zh: "占用最高",
            hk: "佔用最高",
            tw: "佔用最高",
            en: "Highest usage",
            ja: "使用率の高い順",
            ko: "사용량 높은 순"
        ),
        "dashboard.samplingProcesses": LocalizedText(
            zh: "正在采样…",
            hk: "正在取樣…",
            tw: "正在取樣…",
            en: "Sampling…",
            ja: "サンプリング中…",
            ko: "샘플링 중…"
        ),
        "dashboard.updateAvailableFormat": LocalizedText(
            zh: "新版本 %@ 可用",
            hk: "新版本 %@ 可用",
            tw: "新版本 %@ 可用",
            en: "Version %@ available",
            ja: "バージョン %@ が利用可能",
            ko: "버전 %@ 사용 가능"
        ),
        "dashboard.view": LocalizedText(
            zh: "查看",
            hk: "查看",
            tw: "檢視",
            en: "View",
            ja: "表示",
            ko: "보기"
        ),
        "dashboard.updateHelp": LocalizedText(
            zh: "打开「设置 › 关于」查看并安装更新",
            hk: "開啟「設定 › 關於」查看並安裝更新",
            tw: "開啟「設定 › 關於」檢視並安裝更新",
            en: "Open Settings › About to view and install the update",
            ja: "「設定 › 情報」を開いてアップデートを確認・インストール",
            ko: "'설정 › 정보'를 열어 업데이트를 확인하고 설치하세요"
        ),
        "dashboard.updateAccessibilityFormat": LocalizedText(
            zh: "有新版本 %@, 点击打开关于页",
            hk: "有新版本 %@，點擊開啟關於頁",
            tw: "有新版本 %@，點擊開啟關於頁",
            en: "New version %@ available; click to open About",
            ja: "新しいバージョン %@ があります。クリックで情報ページを開きます",
            ko: "새 버전 %@ 사용 가능, 클릭하여 정보 페이지 열기"
        ),
        "dashboard.settings": LocalizedText(
            zh: "设置",
            hk: "設定",
            tw: "設定",
            en: "Settings",
            ja: "設定",
            ko: "설정"
        ),
        "dashboard.activityMonitor": LocalizedText(
            zh: "活动监视器",
            hk: "活動監視器",
            tw: "活動監視器",
            en: "Activity Monitor",
            ja: "アクティビティモニタ",
            ko: "활성 상태 보기"
        ),
        "dashboard.quit": LocalizedText(
            zh: "退出",
            hk: "結束",
            tw: "結束",
            en: "Quit",
            ja: "終了",
            ko: "종료"
        ),

        // MARK: - 指标与卡片名称
        "item.memory": LocalizedText(
            zh: "内存",
            hk: "記憶體",
            tw: "記憶體",
            en: "Memory",
            ja: "メモリ",
            ko: "메모리"
        ),
        "item.network": LocalizedText(
            zh: "网络",
            hk: "網絡",
            tw: "網路",
            en: "Network",
            ja: "ネットワーク",
            ko: "네트워크"
        ),
        "item.disk": LocalizedText(
            zh: "磁盘",
            hk: "磁碟",
            tw: "磁碟",
            en: "Disk",
            ja: "ディスク",
            ko: "디스크"
        ),
        "item.cpuTemperature": LocalizedText(
            zh: "CPU 温度",
            hk: "CPU 溫度",
            tw: "CPU 溫度",
            en: "CPU Temperature",
            ja: "CPU 温度",
            ko: "CPU 온도"
        ),
        "item.gpuTemperature": LocalizedText(
            zh: "GPU 温度",
            hk: "GPU 溫度",
            tw: "GPU 溫度",
            en: "GPU Temperature",
            ja: "GPU 温度",
            ko: "GPU 온도"
        ),
        "item.fan": LocalizedText(
            zh: "风扇",
            hk: "風扇",
            tw: "風扇",
            en: "Fan",
            ja: "ファン",
            ko: "팬"
        ),
        "item.thermal": LocalizedText(
            zh: "温度",
            hk: "溫度",
            tw: "溫度",
            en: "Temperature",
            ja: "温度",
            ko: "온도"
        ),
        "item.power": LocalizedText(
            zh: "功耗",
            hk: "功耗",
            tw: "功耗",
            en: "Power",
            ja: "消費電力",
            ko: "전력"
        ),
        "item.cpuUsage": LocalizedText(
            zh: "CPU 占用",
            hk: "CPU 使用率",
            tw: "CPU 使用率",
            en: "CPU Usage",
            ja: "CPU 使用率",
            ko: "CPU 사용률"
        ),
        "item.memoryUsage": LocalizedText(
            zh: "内存占用",
            hk: "記憶體使用量",
            tw: "記憶體使用量",
            en: "Memory Usage",
            ja: "メモリ使用量",
            ko: "메모리 사용량"
        ),
        "item.diskIO": LocalizedText(
            zh: "磁盘读写",
            hk: "磁碟讀寫",
            tw: "磁碟讀寫",
            en: "Disk I/O",
            ja: "ディスク読み書き",
            ko: "디스크 읽기/쓰기"
        ),

        // MARK: - 成对指标(菜单栏两行块)
        "item.cpuGpuTemperature": LocalizedText(
            zh: "CPU + GPU 温度",
            hk: "CPU + GPU 溫度",
            tw: "CPU + GPU 溫度",
            en: "CPU + GPU Temperature",
            ja: "CPU + GPU 温度",
            ko: "CPU + GPU 온도"
        ),
        "item.cpuCoreUsage": LocalizedText(
            zh: "P 核 + E 核",
            hk: "P 核 + E 核",
            tw: "P 核 + E 核",
            en: "P + E Cores",
            ja: "P + E コア",
            ko: "P + E 코어"
        ),
        "item.diskCapacity": LocalizedText(
            zh: "磁盘容量",
            hk: "磁碟容量",
            tw: "磁碟容量",
            en: "Disk Capacity",
            ja: "ディスク容量",
            ko: "디스크 용량"
        ),
        "item.cpuUsageTemperature": LocalizedText(
            zh: "CPU 占用 + 温度",
            hk: "CPU 使用率 + 溫度",
            tw: "CPU 使用率 + 溫度",
            en: "CPU Usage + Temp",
            ja: "CPU 使用率 + 温度",
            ko: "CPU 사용률 + 온도"
        ),
        "item.cpuTemperatureFan": LocalizedText(
            zh: "CPU 温度 + 风扇",
            hk: "CPU 溫度 + 風扇",
            tw: "CPU 溫度 + 風扇",
            en: "CPU Temp + Fan",
            ja: "CPU 温度 + ファン",
            ko: "CPU 온도 + 팬"
        ),
        "item.powerFan": LocalizedText(
            zh: "功耗 + 风扇",
            hk: "功耗 + 風扇",
            tw: "功耗 + 風扇",
            en: "Power + Fan",
            ja: "消費電力 + ファン",
            ko: "전력 + 팬"
        ),
        "menuBar.diskUsedShort": LocalizedText(
            zh: "用",
            hk: "用",
            tw: "用",
            en: "U",
            ja: "使",
            ko: "사"
        ),
        "menuBar.diskFreeShort": LocalizedText(
            zh: "余",
            hk: "餘",
            tw: "餘",
            en: "F",
            ja: "空",
            ko: "여"
        ),
        "menuBar.usedLong": LocalizedText(
            zh: "已用",
            hk: "已用",
            tw: "已用",
            en: "Used",
            ja: "使用中",
            ko: "사용"
        ),
        "menuBar.freeLong": LocalizedText(
            zh: "可用",
            hk: "可用",
            tw: "可用",
            en: "Free",
            ja: "空き",
            ko: "여유"
        ),
        "menuBar.cpuUsageLong": LocalizedText(
            zh: "CPU 占用",
            hk: "CPU 使用率",
            tw: "CPU 使用率",
            en: "CPU Usage",
            ja: "CPU 使用率",
            ko: "CPU 사용률"
        ),

        // MARK: - CPU 核心
        "core.performance": LocalizedText(
            zh: "性能核",
            hk: "效能核心",
            tw: "效能核心",
            en: "Performance",
            ja: "高性能コア",
            ko: "고성능 코어"
        ),
        "core.efficiency": LocalizedText(
            zh: "能效核",
            hk: "節能核心",
            tw: "節能核心",
            en: "Efficiency",
            ja: "高効率コア",
            ko: "고효율 코어"
        ),

        // MARK: - 内存压力
        "pressure.critical": LocalizedText(
            zh: "紧急",
            hk: "緊急",
            tw: "緊急",
            en: "Critical",
            ja: "緊急",
            ko: "심각"
        ),
        "pressure.warning": LocalizedText(
            zh: "警告",
            hk: "警告",
            tw: "警告",
            en: "Warning",
            ja: "警告",
            ko: "경고"
        ),
        "pressure.normal": LocalizedText(
            zh: "正常",
            hk: "正常",
            tw: "正常",
            en: "Normal",
            ja: "正常",
            ko: "정상"
        ),

        // MARK: - 运行时长
        "uptime.daysHours": LocalizedText(
            zh: "%d 天 %d 小时",
            hk: "%d 天 %d 小時",
            tw: "%d 天 %d 小時",
            en: "%dd %dh",
            ja: "%d日 %d時間",
            ko: "%d일 %d시간"
        ),
        "uptime.hoursMinutes": LocalizedText(
            zh: "%d 小时 %d 分钟",
            hk: "%d 小時 %d 分鐘",
            tw: "%d 小時 %d 分鐘",
            en: "%dh %dm",
            ja: "%d時間 %d分",
            ko: "%d시간 %d분"
        ),
        "uptime.minutes": LocalizedText(
            zh: "%d 分钟",
            hk: "%d 分鐘",
            tw: "%d 分鐘",
            en: "%dm",
            ja: "%d分",
            ko: "%d분"
        ),

        // MARK: - 温度传感器
        "sensor.battery": LocalizedText(
            zh: "电池温度",
            hk: "電池溫度",
            tw: "電池溫度",
            en: "Battery Temperature",
            ja: "バッテリー温度",
            ko: "배터리 온도"
        ),
        "sensor.charging": LocalizedText(
            zh: "充电器温度",
            hk: "充電器溫度",
            tw: "充電器溫度",
            en: "Charger Temperature",
            ja: "充電器温度",
            ko: "충전기 온도"
        ),
        "sensor.ioChip": LocalizedText(
            zh: "接口控制器温度",
            hk: "介面控制器溫度",
            tw: "介面控制器溫度",
            en: "I/O Controller Temperature",
            ja: "I/Oコントローラ温度",
            ko: "I/O 컨트롤러 온도"
        ),
        "sensor.powerManagement": LocalizedText(
            zh: "电源管理芯片邻近温度",
            hk: "電源管理晶片鄰近溫度",
            tw: "電源管理晶片鄰近溫度",
            en: "Power Controller Proximity",
            ja: "電源管理チップ近接温度",
            ko: "전원 관리 칩 근접 온도"
        ),

        "sensor.cpuHotspot": LocalizedText(
            zh: "处理器最高温度",
            hk: "處理器最高溫度",
            tw: "處理器最高溫度",
            en: "Processor Peak Temperature",
            ja: "プロセッサ最高温度",
            ko: "프로세서 최고 온도"
        ),
        "sensor.cpuAverage": LocalizedText(
            zh: "处理器平均温度",
            hk: "處理器平均溫度",
            tw: "處理器平均溫度",
            en: "Processor Average Temperature",
            ja: "プロセッサ平均温度",
            ko: "프로세서 평균 온도"
        ),
        "sensor.cpuSmoothed": LocalizedText(
            zh: "处理器封装温度",
            hk: "處理器封裝溫度",
            tw: "處理器封裝溫度",
            en: "Processor Package Temperature",
            ja: "プロセッサパッケージ温度",
            ko: "프로세서 패키지 온도"
        ),
        "sensor.socDie": LocalizedText(
            zh: "芯片核心温度",
            hk: "晶片核心溫度",
            tw: "晶片核心溫度",
            en: "SoC Die Temperature",
            ja: "SoC ダイ温度",
            ko: "SoC 다이 온도"
        ),
        "sensor.cpuSensor": LocalizedText(
            zh: "处理器温度传感器",
            hk: "處理器溫度感測器",
            tw: "處理器溫度感測器",
            en: "Processor Temperature Sensor",
            ja: "プロセッサ温度センサー",
            ko: "프로세서 온도 센서"
        ),
        "sensor.gpuSensor": LocalizedText(
            zh: "图形处理器温度传感器",
            hk: "圖形處理器溫度感測器",
            tw: "圖形處理器溫度感測器",
            en: "GPU Temperature Sensor",
            ja: "GPU 温度センサー",
            ko: "GPU 온도 센서"
        ),
        "sensor.memoryVRM": LocalizedText(
            zh: "内存供电温度",
            hk: "記憶體供電溫度",
            tw: "記憶體供電溫度",
            en: "Memory Power Temperature",
            ja: "メモリ電源温度",
            ko: "메모리 전원 온도"
        ),
        "sensor.powerInput": LocalizedText(
            zh: "电源输入温度",
            hk: "電源輸入溫度",
            tw: "電源輸入溫度",
            en: "Power Input Temperature",
            ja: "電源入力温度",
            ko: "전원 입력 온도"
        ),
        "sensor.wireless": LocalizedText(
            zh: "无线模块温度",
            hk: "無線模組溫度",
            tw: "無線模組溫度",
            en: "Wireless Module Temperature",
            ja: "ワイヤレスモジュール温度",
            ko: "무선 모듈 온도"
        ),
        "sensor.ambient": LocalizedText(
            zh: "环境温度",
            hk: "環境溫度",
            tw: "環境溫度",
            en: "Ambient Temperature",
            ja: "環境温度",
            ko: "주변 온도"
        ),
        "sensor.mainboard": LocalizedText(
            zh: "主板温度",
            hk: "主機板溫度",
            tw: "主機板溫度",
            en: "Mainboard Temperature",
            ja: "マザーボード温度",
            ko: "메인보드 온도"
        ),
        "sensor.powerSensor": LocalizedText(
            zh: "电源传感器",
            hk: "電源感測器",
            tw: "電源感測器",
            en: "Power Sensor",
            ja: "電源センサー",
            ko: "전원 센서"
        ),
        "sensor.nand": LocalizedText(
            zh: "闪存温度",
            hk: "快閃記憶體溫度",
            tw: "快閃記憶體溫度",
            en: "NAND Flash Temperature",
            ja: "フラッシュメモリ温度",
            ko: "플래시 메모리 온도"
        ),
        "sensor.other": LocalizedText(
            zh: "其它温度传感器",
            hk: "其他溫度感測器",
            tw: "其他溫度感測器",
            en: "Other Temperature Sensor",
            ja: "その他の温度センサー",
            ko: "기타 온도 센서"
        ),
        "sensor.cpuCore": LocalizedText(
            zh: "处理器核心",
            hk: "處理器核心",
            tw: "處理器核心",
            en: "Processor Core",
            ja: "プロセッサコア",
            ko: "프로세서 코어"
        ),
        "sensor.gpuCluster": LocalizedText(
            zh: "图形处理器簇",
            hk: "圖形處理器叢集",
            tw: "圖形處理器叢集",
            en: "GPU Cluster",
            ja: "GPUクラスタ",
            ko: "GPU 클러스터"
        ),
        "sensor.eCoreName": LocalizedText(
            zh: "能效核",
            hk: "節能核心",
            tw: "節能核心",
            en: "Efficiency Core",
            ja: "高効率コア",
            ko: "고효율 코어"
        ),
        "sensor.heapName": LocalizedText(
            zh: "散热片",
            hk: "散熱片",
            tw: "散熱片",
            en: "Heatsink",
            ja: "ヒートシンク",
            ko: "방열판"
        ),
        "sensor.socComplexName": LocalizedText(
            zh: "芯片复合体",
            hk: "晶片複合體",
            tw: "晶片複合體",
            en: "SoC Complex",
            ja: "SoC コンポジット",
            ko: "SoC 복합체"
        ),
        "sensor.pmuName": LocalizedText(
            zh: "电源管理芯片",
            hk: "電源管理晶片",
            tw: "電源管理晶片",
            en: "Power Controller",
            ja: "電源管理チップ",
            ko: "전원 관리 칩"
        ),
        "sensor.pmu2Name": LocalizedText(
            zh: "副电源管理芯片",
            hk: "副電源管理晶片",
            tw: "副電源管理晶片",
            en: "Secondary Power Controller",
            ja: "サブ電源管理チップ",
            ko: "보조 전원 관리 칩"
        ),
        "sensor.pmuNTC": LocalizedText(
            zh: "电源管理芯片 · 热敏电阻",
            hk: "電源管理晶片 · 熱敏電阻",
            tw: "電源管理晶片 · 熱敏電阻",
            en: "Power Controller · Thermistor",
            ja: "電源管理チップ・サーミスタ",
            ko: "전원 관리 칩 · 서미스터"
        ),
        "sensor.pmu2NTC": LocalizedText(
            zh: "副电源管理芯片 · 热敏电阻",
            hk: "副電源管理晶片 · 熱敏電阻",
            tw: "副電源管理晶片 · 熱敏電阻",
            en: "Secondary Power Controller · Thermistor",
            ja: "サブ電源管理チップ・サーミスタ",
            ko: "보조 전원 관리 칩 · 서미스터"
        ),
        "sensor.gauge": LocalizedText(
            zh: "电池电量计",
            hk: "電池電量計",
            tw: "電池電量計",
            en: "Battery Gauge",
            ja: "バッテリーゲージ",
            ko: "배터리 게이지"
        ),
        "sensor.skin": LocalizedText(
            zh: "机身表面",
            hk: "機身表面",
            tw: "機身表面",
            en: "Enclosure Surface",
            ja: "筐体表面",
            ko: "본체 표면"
        ),
        "sensor.palm": LocalizedText(
            zh: "掌托",
            hk: "掌托",
            tw: "掌托",
            en: "Palm Rest",
            ja: "パームレスト",
            ko: "팜 레스트"
        ),
        "sensor.aux": LocalizedText(
            zh: "辅助温度传感器",
            hk: "輔助溫度感測器",
            tw: "輔助溫度感測器",
            en: "Auxiliary Sensor",
            ja: "補助センサー",
            ko: "보조 센서"
        ),
        "sensor.memory": LocalizedText(
            zh: "内存传感器",
            hk: "記憶體感測器",
            tw: "記憶體感測器",
            en: "Memory Sensor",
            ja: "メモリセンサー",
            ko: "메모리 센서"
        ),

        // MARK: - 风扇
        "fan.single": LocalizedText(
            zh: "风扇",
            hk: "風扇",
            tw: "風扇",
            en: "Fan",
            ja: "ファン",
            ko: "팬"
        ),
        "fan.indexedFormat": LocalizedText(
            zh: "风扇 %d",
            hk: "風扇 %d",
            tw: "風扇 %d",
            en: "Fan %d",
            ja: "ファン %d",
            ko: "팬 %d"
        ),

        // MARK: - 更新错误
        "update.error.offline": LocalizedText(
            zh: "未连接网络",
            hk: "未連接網絡",
            tw: "未連接網路",
            en: "No internet connection",
            ja: "ネットワークに接続されていません",
            ko: "네트워크에 연결되지 않음"
        ),
        "update.error.timeout": LocalizedText(
            zh: "连接超时, 请稍后重试",
            hk: "連接逾時，請稍後重試",
            tw: "連線逾時，請稍後重試",
            en: "Connection timed out. Try again later.",
            ja: "接続がタイムアウトしました。後でもう一度お試しください。",
            ko: "연결 시간이 초과되었습니다. 나중에 다시 시도하세요."
        ),
        "update.error.github": LocalizedText(
            zh: "无法连接 GitHub",
            hk: "無法連接 GitHub",
            tw: "無法連線 GitHub",
            en: "Can't reach GitHub",
            ja: "GitHub に接続できません",
            ko: "GitHub에 연결할 수 없음"
        ),
        "update.error.cancelled": LocalizedText(
            zh: "已取消",
            hk: "已取消",
            tw: "已取消",
            en: "Cancelled",
            ja: "キャンセルされました",
            ko: "취소됨"
        ),
        "update.error.decoding": LocalizedText(
            zh: "更新信息格式无法识别",
            hk: "更新資訊格式無法辨識",
            tw: "更新資訊格式無法辨識",
            en: "Unrecognized update information",
            ja: "アップデート情報の形式を認識できません",
            ko: "업데이트 정보 형식을 인식할 수 없음"
        ),
        "update.error.generic": LocalizedText(
            zh: "检查失败",
            hk: "檢查失敗",
            tw: "檢查失敗",
            en: "Check failed",
            ja: "確認に失敗しました",
            ko: "확인 실패"
        ),
        "update.error.rateLimited": LocalizedText(
            zh: "请求过于频繁, 请稍后再试",
            hk: "請求過於頻繁，請稍後再試",
            tw: "請求過於頻繁，請稍後再試",
            en: "Too many requests. Try again later.",
            ja: "リクエストが多すぎます。後でもう一度お試しください。",
            ko: "요청이 너무 많습니다. 나중에 다시 시도하세요."
        ),
        "update.error.noRelease": LocalizedText(
            zh: "仓库还没有发布版本",
            hk: "儲存庫尚未發布版本",
            tw: "儲存庫尚未發布版本",
            en: "No releases published yet",
            ja: "まだリリースが公開されていません",
            ko: "아직 공개된 릴리스가 없습니다"
        ),
        "update.error.httpFormat": LocalizedText(
            zh: "GitHub 返回错误 %d",
            hk: "GitHub 傳回錯誤 %d",
            tw: "GitHub 傳回錯誤 %d",
            en: "GitHub returned error %d",
            ja: "GitHub がエラー %d を返しました",
            ko: "GitHub에서 오류 %d 반환"
        ),
        "update.error.noDownloads": LocalizedText(
            zh: "找不到「下载」文件夹",
            hk: "找不到「下載」資料夾",
            tw: "找不到「下載」資料夾",
            en: "Can't find the Downloads folder",
            ja: "「ダウンロード」フォルダが見つかりません",
            ko: "'다운로드' 폴더를 찾을 수 없음"
        ),

        // MARK: - 安装错误
        "installer.error.badArchive": LocalizedText(
            zh: "更新包已损坏",
            hk: "更新包已損壞",
            tw: "更新包已損壞",
            en: "The update archive is damaged",
            ja: "アップデートパッケージが破損しています",
            ko: "업데이트 패키지가 손상되었습니다"
        ),
        "installer.error.bundleNotFound": LocalizedText(
            zh: "更新包里没有 App",
            hk: "更新包裡沒有 App",
            tw: "更新包裡沒有 App",
            en: "The update archive doesn't contain the app",
            ja: "アップデートパッケージにAppが含まれていません",
            ko: "업데이트 패키지에 앱이 없습니다"
        ),
        "installer.error.identityMismatchFormat": LocalizedText(
            zh: "应用标识不符(%@)",
            hk: "應用程式識別碼不符(%@)",
            tw: "應用程式識別碼不符(%@)",
            en: "Bundle identifier mismatch (%@)",
            ja: "アプリの識別子が一致しません(%@)",
            ko: "앱 식별자가 일치하지 않음(%@)"
        ),
        "installer.error.versionNotNewerFormat": LocalizedText(
            zh: "更新包版本不高于当前版本(%@)",
            hk: "更新包版本不高於目前版本(%@)",
            tw: "更新包版本不高於目前版本(%@)",
            en: "The update version isn't newer than the current version (%@)",
            ja: "アップデートのバージョンが現在のバージョンより新しくありません(%@)",
            ko: "업데이트 버전이 현재 버전보다 새롭지 않음(%@)"
        ),
        "installer.error.signatureInvalidFormat": LocalizedText(
            zh: "更新包签名校验失败(%@)",
            hk: "更新包簽名驗證失敗(%@)",
            tw: "更新包簽名驗證失敗(%@)",
            en: "Update signature verification failed (%@)",
            ja: "アップデートの署名検証に失敗しました(%@)",
            ko: "업데이트 서명 검증 실패(%@)"
        ),
        "installer.error.stagingFailedFormat": LocalizedText(
            zh: "无法写入安装位置(%@)",
            hk: "無法寫入安裝位置(%@)",
            tw: "無法寫入安裝位置(%@)",
            en: "Can't write to the install location (%@)",
            ja: "インストール先に書き込めません(%@)",
            ko: "설치 위치에 쓸 수 없음(%@)"
        ),
        "installer.blocker.readOnlyVolume": LocalizedText(
            zh: "正在从磁盘映像运行, 请先拖进应用程序",
            hk: "正在從磁碟映像執行，請先拖進應用程式",
            tw: "正在從磁碟映像執行，請先拖進應用程式",
            en: "Running from a disk image; move MonitorBar to Applications first",
            ja: "ディスクイメージから実行されています。「アプリケーション」に移動してください",
            ko: "디스크 이미지에서 실행 중입니다. 먼저 '응용 프로그램'으로 옮기세요"
        ),
        "installer.blocker.derivedData": LocalizedText(
            zh: "正在从 Xcode 构建目录运行",
            hk: "正在從 Xcode 建置目錄執行",
            tw: "正在從 Xcode 建置目錄執行",
            en: "Running from an Xcode build directory",
            ja: "Xcodeのビルドディレクトリから実行されています",
            ko: "Xcode 빌드 디렉터리에서 실행 중입니다"
        ),
        "installer.blocker.noWriteFormat": LocalizedText(
            zh: "没有写入「%@」的权限",
            hk: "沒有寫入「%@」的權限",
            tw: "沒有寫入「%@」的權限",
            en: "No permission to write to “%@”",
            ja: "「%@」への書き込み権限がありません",
            ko: "'%@'에 쓸 권한이 없습니다"
        ),
        "installer.error.codesignFailed": LocalizedText(
            zh: "codesign --verify 未通过",
            hk: "codesign --verify 未通過",
            tw: "codesign --verify 未通過",
            en: "codesign --verify failed",
            ja: "codesign --verify に失敗しました",
            ko: "codesign --verify 실패"
        ),
        "installer.error.exitCodeFormat": LocalizedText(
            zh: "%@ 退出码 %d",
            hk: "%@ 結束碼 %d",
            tw: "%@ 結束碼 %d",
            en: "%@ exited with code %d",
            ja: "%@ が終了コード %d で終了しました",
            ko: "%@ 종료 코드 %d"
        ),
    ]
}
