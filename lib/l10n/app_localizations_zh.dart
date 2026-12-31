import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get statementInbox => '账单核对';

  @override
  String get statementReminderTitle => '有新账单待核对';

  @override
  String get statementReminderBody => '点按前往网页核对账单';

  @override
  String get statementInboxWeb => '在网页中核对账单';

  @override
  String statementInboxPending(int count) {
    return '$count 份待核对，点按前往网页';
  }

  @override
  String get statementInboxOpenFailed => '无法打开账单核对网页，请检查浏览器设置。';

  @override
  String get galleryBatchTitle => '相册多选记账';

  @override
  String gallerySelected(int total) {
    return '已选 $total 张图片';
  }

  @override
  String get galleryComplete => '记账完成';

  @override
  String get galleryResult => '记账结果';

  @override
  String galleryRetryOne(int index) {
    return '重试第 $index 张';
  }

  @override
  String get galleryRetrying => '正在重新识别';

  @override
  String galleryRetryDetail(int index) {
    return '第 $index 张图片 · 已保存的账单不会重复记账';
  }

  @override
  String galleryProgress(int done, int total) {
    return '已处理 $done/$total 张图片';
  }

  @override
  String gallerySummary(int success, int total, int bills) {
    return '$total 张图片中有 $success 张已记账，共保存 $bills 笔。';
  }

  @override
  String galleryImageIssue(int index, String issue) {
    return '第 $index 张：$issue';
  }

  @override
  String get galleryRecognitionFailed => '识别失败。';

  @override
  String get galleryAttachmentFailed => '账单已保存，但附件保存失败。';

  @override
  String get galleryRetry => '重试识别失败的图片';

  @override
  String agentQueryFlowCount(int count, String flow) {
    return '$count 笔$flow';
  }

  @override
  String agentQueryOpenBills(String countLabel) {
    return '查看 $countLabel';
  }

  @override
  String get agentQueryIncomeAndExpense => '收支';

  @override
  String agentQueryTotalByDate(String date, String flow) {
    return '截至$date，本月$flow';
  }

  @override
  String get agentQueryBasis => '查账依据';

  @override
  String agentQueryReading(String scope) {
    return '正在查$scope';
  }

  @override
  String agentQueryThisMonthFlow(String flow) {
    return '本月$flow';
  }

  @override
  String agentQueryReady(String countLabel) {
    return '已查 $countLabel，整理中';
  }

  @override
  String get agentQueryReadyPrivate => '已查到结果，整理中';

  @override
  String agentQueryBasisRange(String start, String end) {
    return '$start 至 $end';
  }

  @override
  String get agentQueryStatsExcluded => '排除内部转账及不计收支的账单';

  @override
  String get agentQueryStatsIncluded => '含标为不计收支的账单，排除内部转账';

  @override
  String get agentQueryRetained => '文字解读已中断，查账结果已保留';

  @override
  String get agentQueryResume => '继续解读';

  @override
  String get agentQueryRetry => '重新查账';

  @override
  String get agentQueryReadFailed => '账本查询未完成';

  @override
  String get agentEvidenceScope => '查询范围';

  @override
  String get agentEvidenceNextPage => '下一页';

  @override
  String get agentEvidenceLedgerChanged => '当前账本已切换';

  @override
  String get agentEvidenceBills => '查看相关账单';

  @override
  String agentEvidenceCount(int count) {
    return '共 $count 笔';
  }

  @override
  String get agentEvidenceFirstPage => '回到第一页';

  @override
  String get agentEvidenceExcluded => '已按本次试算排除';

  @override
  String get agentDepthAuto => '自动';

  @override
  String get agentDepthAutoDescription => '随问题调整，综合复盘最多 8 轮';

  @override
  String get agentReceiptUnavailable => '原回执中有账单已撤销或已移出这个账本。';

  @override
  String get agentReceiptInterrupted => '账单已保存，后续答复中断了。';

  @override
  String get agentReceiptPartlySaved => '部分账单未能保存，下面是已记入的账单。';

  @override
  String get agentQueryPartial => '还有查询未完成，可以接着核对。';

  @override
  String get agentMonthlyReview => '复盘这个账期';

  @override
  String get agentMonthlyReviewPrompt => '复盘洞察页选中的账期，对比上一个可比期间的收支和分类，解释最大的变化。';

  @override
  String get agentActivityPreparing => '正在处理你的问题…';

  @override
  String get agentActivityAwaitingModel => '正在等待模型响应…';

  @override
  String get agentActivityThinking => '模型正在思考…';

  @override
  String get agentActivityGenerating => '正在整理回答…';

  @override
  String agentExecutionCompletedSummary(int count) {
    return '已完成 $count 项操作';
  }

  @override
  String get agentExecutionFailedSummary => '部分操作未完成';

  @override
  String get agentActivityUnknownTool => '本地操作';

  @override
  String get agentActivityOverview => '收支概览';

  @override
  String get agentActivityTrend => '支出趋势';

  @override
  String get agentActivityCategories => '支出分类';

  @override
  String get agentActivityLeafCategories => '明细分类';

  @override
  String agentActivityCategoryScope(String categories) {
    return '分类：$categories';
  }

  @override
  String agentActivityReturnedRows(int count) {
    return '已返回 $count 笔交易';
  }

  @override
  String agentActivityReturnedGroups(int count) {
    return '已返回 $count 个分组';
  }

  @override
  String get agentActivityTruncated => '仅返回部分结果';

  @override
  String get agentFollowUpRotate => '换一组';

  @override
  String get agentScrollToLatest => '回到最新消息';

  @override
  String get agentSuggestionHealthTitle => '财务健康分析';

  @override
  String get agentSuggestionHealthPrompt => '分析本月收支平衡和储蓄率，并按月列出最近六个月的支出趋势。基于查询结果给出财务健康分析和建议，数据不足时说明限制。';

  @override
  String get agentSuggestionSummaryTitle => '本月支出总结';

  @override
  String get agentSuggestionSummaryPrompt => '总结本月支出，分析主要一级分类及占比，并给出节约开支的建议。请依据实际查询结果，数据不足时说明限制。';

  @override
  String get agentSuggestionAnalysisTitle => '分类占比分析';

  @override
  String get agentSuggestionAnalysisPrompt => '分析本月一级分类支出占比和主要支出类别，给出优化建议。不要仅凭占比断言某项消费不合理，数据不足时说明限制。';

  @override
  String get agentSuggestionBudgetTitle => '预算规划建议';

  @override
  String get agentSuggestionBudgetPrompt => '根据本月收支、一级分类支出占比和最近六个月的月度支出趋势，提供下月分类预算规划建议。仅提供建议，不创建或修改预算；数据不足时说明限制。';

  @override
  String get agentSuggestionAnomalyTitle => '异常支出检查';

  @override
  String get agentSuggestionAnomalyPrompt => '查看最近三十天的交易明细及收支概览，指出其中值得关注的大额或重复交易，并说明判断依据。这只是返回明细范围内的初步检查，不代表全部交易的异常扫描，不把正常消费直接定性为异常。';

  @override
  String get agentSuggestionSavingTitle => '省钱小贴士';

  @override
  String get agentSuggestionSavingPrompt => '分析本月一级分类支出占比和最近六个月的月度支出趋势，给出三到五条实用的省钱建议。依据实际查询结果，不推断未提供的个人情况；数据不足时说明限制。';

  @override
  String get agentFollowUpTitle => '继续了解';

  @override
  String agentFollowUpRange(String start, String end) {
    return '$start 至 $end（不含结束时间）';
  }

  @override
  String get agentFollowUpAllCategories => '全部支出分类';

  @override
  String get agentFollowUpCategoryTitle => '查看分类占比';

  @override
  String agentFollowUpCategoryPrompt(String range) {
    return '查询 $range 的一级分类支出占比。';
  }

  @override
  String get agentFollowUpTrendTitle => '查看支出趋势';

  @override
  String agentFollowUpTrendPrompt(String category, String range) {
    return '按月列出 $range 中$category的支出，不做同比或环比比较。';
  }

  @override
  String get agentFollowUpCompareTitle => '查看环比变化';

  @override
  String agentFollowUpComparePrompt(String category, String range) {
    return '按月列出 $range 中$category的支出及相邻月份环比变化。';
  }

  @override
  String agentFollowUpLeafTitle(String category) {
    return '细看$category';
  }

  @override
  String agentFollowUpLeafPrompt(String category, String range) {
    return '查询 $range 中「$category」的明细分类支出占比。';
  }

  @override
  String get agentFollowUpOverviewTitle => '查看收支概览';

  @override
  String agentFollowUpOverviewPrompt(String range) {
    return '查询 $range 的总收入、总支出和结余。';
  }

  @override
  String get aiConsentTitle => '使用云端 AI 服务前';

  @override
  String get aiConsentBody => '云端 AI 功能会将相关数据发送给你所配置的第三方 AI 服务商进行处理:\n\n• 发送给谁:默认「智谱 GLM」(open.bigmodel.cn,由智谱华章运营);若你自行配置了其它第三方 AI 服务商,则发送给你填写的服务商。\n• 发送什么:你主动用于识别/对话的内容 —— 账单图片、语音录音、你输入的文字,以及为完成识别/分析所需的分类名称、账户名称和相关交易记录。\n• 用途:仅用于账单识别、记账与你发起的对话分析;蜜蜂记账自身不收集、不存储这些数据。\n\n数据由该第三方服务商按其隐私政策处理。同意后可使用云端 AI 服务。';

  @override
  String get aiConsentAgree => '同意';

  @override
  String get aboutPrivacyPolicy => '隐私政策';

  @override
  String get aboutChangelog => '更新日志';

  @override
  String get appTitle => '蜜蜂记账';

  @override
  String get tabHome => '明细';

  @override
  String get tabInsights => '洞察';

  @override
  String get tabAssets => '资产';

  @override
  String get tabRecord => '记账';

  @override
  String get tabMine => '我的';

  @override
  String get commonCancel => '取消';

  @override
  String get commonConfirm => '确定';

  @override
  String get commonSave => '保存';

  @override
  String get commonDelete => '删除';

  @override
  String get commonAdd => '添加';

  @override
  String get commonEdit => '编辑';

  @override
  String get commonMore => '更多';

  @override
  String get commonOk => '确定';

  @override
  String get commonKnow => '知道了';

  @override
  String get commonNo => '否';

  @override
  String get commonEmpty => '暂无数据';

  @override
  String get commonError => '错误';

  @override
  String get commonSuccess => '成功';

  @override
  String get commonFailed => '失败';

  @override
  String get commonBack => '返回';

  @override
  String get commonNext => '下一步';

  @override
  String get fabActionCamera => '拍照';

  @override
  String get fabActionGallery => '相册';

  @override
  String get fabActionVoice => '语音';

  @override
  String get fabActionVoiceDisabled => '需要启用AI并配置API Key';

  @override
  String get voiceRecordingTitle => '语音记账';

  @override
  String get voiceRecordingPreparing => '准备录音...';

  @override
  String get voiceRecordingInProgress => '正在录音...';

  @override
  String get voiceRecordingProcessing => '正在识别...';

  @override
  String voiceRecordingDuration(int duration) {
    return '录音时长: $duration秒';
  }

  @override
  String get voiceRecordingSuccess => '语音记账成功';

  @override
  String get voiceMicPermissionRestricted => '设备管理策略限制了麦克风权限';

  @override
  String get voiceRecordingNoLedger => '未找到当前账本';

  @override
  String get voiceRecordingNoInfo => '未识别到记账信息';

  @override
  String get voiceRecordingPermissionDenied => '需要麦克风权限才能录音';

  @override
  String get voiceRecordingPermissionDeniedTitle => '需要麦克风权限';

  @override
  String get voiceRecordingPermissionDeniedMessage => '语音记账功能需要使用麦克风权限。请在系统设置中允许蜜蜂记账访问麦克风。';

  @override
  String voiceRecordingStartFailed(String error) {
    return '启动录音失败: $error';
  }

  @override
  String voiceRecordingFailed(String error) {
    return '录音失败: $error';
  }

  @override
  String voiceRecordingRecognizeFailed(String error) {
    return '识别失败: $error';
  }

  @override
  String voiceRecordingNoInfoDetected(String text) {
    return '未能识别账单信息: $text';
  }

  @override
  String get voiceRecordingNoSpeech => '未检测到语音输入';

  @override
  String get voiceRecordingHoldToTalk => '按住 说话';

  @override
  String get voiceRecordingReleaseToFinish => '松手结束录音';

  @override
  String get voiceRecordingTooShort => '录音时间过短';

  @override
  String get voiceRecordingResultLabel => '识别结果：';

  @override
  String get voiceRecordingAutoHintSpoken => '说完后停顿即可自动识别';

  @override
  String get voiceRecordingAutoHintWaiting => '请开始说话...';

  @override
  String get smartBillingVoiceTrigger => '语音触发方式';

  @override
  String get voiceTriggerModeAuto => '自动检测停顿';

  @override
  String get voiceTriggerModeAutoDesc => '录音后自动判断说完，适合短句快速记账';

  @override
  String get voiceTriggerModeHold => '按住说话';

  @override
  String get voiceTriggerModeHoldDesc => '长按录音、松开结束，适合一次说较多内容';

  @override
  String get smartBillingVoiceSilenceTimeout => '停顿结束时长';

  @override
  String smartBillingVoiceSilenceTimeoutValue(String seconds) {
    return '停顿 $seconds 秒后自动结束识别';
  }

  @override
  String get commonPrevious => '上一步';

  @override
  String get commonFinish => '完成';

  @override
  String get commonClose => '关闭';

  @override
  String get commonOther => '其他';

  @override
  String get commonYesterday => '昨天';

  @override
  String get commonDayBeforeYesterday => '前天';

  @override
  String get commonDayAfterTomorrow => '后天';

  @override
  String get commonSearch => '搜索';

  @override
  String get commonNoteHint => '备注…';

  @override
  String get commonSettings => '设置';

  @override
  String get commonGoSettings => '前往设置';

  @override
  String get commonLanguage => '语言';

  @override
  String get commonCurrent => '当前';

  @override
  String get commonTutorial => '教程';

  @override
  String get commonConfigure => '配置';

  @override
  String get commonPressAgainToExit => '再按一次退出应用';

  @override
  String get commonWeekdayMonday => '星期一';

  @override
  String get commonWeekdayTuesday => '星期二';

  @override
  String get commonWeekdayWednesday => '星期三';

  @override
  String get commonWeekdayThursday => '星期四';

  @override
  String get commonWeekdayFriday => '星期五';

  @override
  String get commonWeekdaySaturday => '星期六';

  @override
  String get commonWeekdaySunday => '星期日';

  @override
  String get homeIncome => '收入';

  @override
  String get homeExpense => '支出';

  @override
  String get homeBalance => '结余';

  @override
  String get homeNoRecords => '还没有记账';

  @override
  String get homeSelectDate => '选择日期';

  @override
  String get homeAppTitle => '蜜蜂记账';

  @override
  String get homeSearch => '搜索';

  @override
  String homeYear(int year) {
    return '$year年';
  }

  @override
  String homeMonth(String month) {
    return '$month月';
  }

  @override
  String get homeNoRecordsSubtext => '点击底部加号，马上记一笔';

  @override
  String homeAnnualReportReminder(int year) {
    return '$year年度账单已生成，回顾你的财务足迹';
  }

  @override
  String get homeAnnualReportView => '查看';

  @override
  String get widgetTodayExpense => '今日支出';

  @override
  String get widgetConsumptionRhythmTitle => '消费节奏';

  @override
  String get widgetConsumptionRhythmRange => '近 30 天';

  @override
  String get widgetConsumptionRhythmStable => '消费很均匀';

  @override
  String get widgetConsumptionRhythmIncrease => '比上周更快';

  @override
  String get widgetConsumptionRhythmDecrease => '比上周更稳';

  @override
  String get widgetConsumptionRhythmEmpty => '近 30 天还没有支出';

  @override
  String get widgetBeeTrailTitle => '记账连续蜂迹';

  @override
  String get widgetBeeTrailStreakSuffix => '天';

  @override
  String get widgetBeeTrailCompletion => '近 28 天完成率';

  @override
  String get widgetBeeTrailEmpty => '今天记一笔，点亮第一格';

  @override
  String get widgetTodayIncome => '今日收入';

  @override
  String get widgetMonthExpense => '本月支出';

  @override
  String get widgetMonthIncome => '本月收入';

  @override
  String get widgetMonthSuffix => '月';

  @override
  String get widgetToday => '今日';

  @override
  String get widgetFrequentCategories => '常用分类';

  @override
  String get widgetNoFrequentCategories => '暂无常用分类';

  @override
  String get widgetAccountBalances => '账户余额';

  @override
  String get widgetSpendingShare => '支出占比';

  @override
  String get widgetAddExpense => '记一笔';

  @override
  String get widgetQuickAddLabel => '记一笔';

  @override
  String get widgetBudgetTotal => '总额';

  @override
  String get widgetBudgetRemaining => '剩';

  @override
  String get widgetNoBudget => '未设预算';

  @override
  String get widgetNoTransactions => '暂无交易';

  @override
  String get widgetRecentTransactions => '最近交易';

  @override
  String get widgetNoAccounts => '暂无账户';

  @override
  String get searchTitle => '搜索';

  @override
  String get searchHint => '搜索备注、分类或金额...';

  @override
  String get searchCategoryHint => '搜索分类名称...';

  @override
  String get searchCategoryFilter => '分类筛选';

  @override
  String get searchMinAmount => '最小金额';

  @override
  String get searchMaxAmount => '最大金额';

  @override
  String get searchNoInput => '输入关键词开始搜索';

  @override
  String get searchNoResults => '未找到匹配的结果';

  @override
  String get searchBatchMode => '批量操作';

  @override
  String searchBatchModeWithCount(Object selected, Object total) {
    return '批量操作 ($selected/$total)';
  }

  @override
  String get searchExitBatchMode => '退出批量操作';

  @override
  String get searchSelectAll => '全选';

  @override
  String get searchDeselectAll => '取消全选';

  @override
  String searchSelectedCount(Object count) {
    return '已选择 $count 项';
  }

  @override
  String get searchBatchSetNote => '设置备注';

  @override
  String get searchBatchChangeCategory => '调整分类';

  @override
  String get reportNetExpense => '净支出';

  @override
  String get reportCashFlow => '资金流水';

  @override
  String get reportSubsequentRefunds => '后续退款';

  @override
  String get reportTransferFee => '转账手续费';

  @override
  String get reportThisPeriod => '只看本期';

  @override
  String get reportCalendarMonth => '自然月';

  @override
  String get searchBatchAllHistory => '全部历史';

  @override
  String get searchBatchBlocked => '以下账单有关联款项，暂不能删除。本次尚未删除任何账单。';

  @override
  String get searchBatchViewLinked => '查看关联款项';

  @override
  String get searchBatchViewRefund => '查看关联退款';

  @override
  String searchBatchOnlyEligible(int count) {
    return '仅删除 $count 笔可删记录';
  }

  @override
  String get searchBatchFailed => '删除失败，未删除任何账单。请检查后重试。';

  @override
  String get searchBatchScopeChanged => '账单或选择范围已变更，本次操作已取消。请重新核对。';

  @override
  String searchBatchDeletedCount(int count, int kept) {
    return '已删除 $count 笔，保留关联账单 $kept 笔';
  }

  @override
  String get searchBatchDeleteConfirmTitle => '确认删除';

  @override
  String searchBatchDeleteConfirmMessage(int count) {
    return '确定要删除选中的 $count 笔记账吗?\n此操作无法撤销。';
  }

  @override
  String get searchBatchSetNoteTitle => '批量设置备注';

  @override
  String searchBatchSetNoteMessage(Object count) {
    return '将为选中的 $count 笔记账设置相同的备注';
  }

  @override
  String get searchBatchSetNoteHint => '输入备注内容 (留空则清空备注)';

  @override
  String searchBatchDeleteSuccess(int count) {
    return '成功删除 $count 笔记账';
  }

  @override
  String searchBatchDeleteFailed(Object error) {
    return '删除失败: $error';
  }

  @override
  String searchBatchSetNoteSuccess(Object count) {
    return '成功为 $count 笔记账设置备注';
  }

  @override
  String searchBatchSetNoteFailed(Object error) {
    return '设置备注失败: $error';
  }

  @override
  String searchBatchChangeCategorySuccess(Object count) {
    return '成功为 $count 笔记账调整分类';
  }

  @override
  String searchBatchChangeCategoryFailed(Object error) {
    return '调整分类失败: $error';
  }

  @override
  String searchResultsCount(int count) {
    return '共 $count 条结果';
  }

  @override
  String get searchSummaryIncome => '收入合计';

  @override
  String get searchSummaryExpense => '支出合计';

  @override
  String get searchFilterTitle => '筛选';

  @override
  String get searchAmountFilter => '金额筛选';

  @override
  String get searchDateFilter => '时间筛选';

  @override
  String get searchStartDate => '开始日期';

  @override
  String get searchEndDate => '结束日期';

  @override
  String get searchNotSet => '未设置';

  @override
  String get searchClearFilter => '清空筛选';

  @override
  String get searchBatchCategoryTransferError => '选中的交易包含转账，无法修改分类';

  @override
  String get searchBatchCategoryTypeError => '选中的交易类型不一致，请选择全部为收入或全部为支出的交易';

  @override
  String get searchDateStart => '开始';

  @override
  String get searchDateEnd => '结束';

  @override
  String get analyticsMonth => '月';

  @override
  String get analyticsYear => '年';

  @override
  String get insightsDefaultScope => '洞察默认视图';

  @override
  String get insightsSwipeYear => '上滑到下一年，下滑到上一年';

  @override
  String get analyticsAll => '全部';

  @override
  String get analyticsCategoryRanking => '分类排行';

  @override
  String get analyticsTotalAmount => '总计';

  @override
  String get analyticsNoDataSubtext => '可左右滑动切换周期，或点击按钮切换收入/支出';

  @override
  String get analyticsSwipeHint => '左右滑动切换周期';

  @override
  String analyticsSwitchTo(String type) {
    return '切换到$type';
  }

  @override
  String get analyticsTipHeader => '提示：顶部胶囊可切换 月/年/全部';

  @override
  String get analyticsSwipeToSwitch => '横滑切换';

  @override
  String get analyticsAllYears => '全部年份';

  @override
  String get analyticsToday => '今天';

  @override
  String get splashAppName => '蜜蜂记账';

  @override
  String get splashSlogan => '一笔一蜜';

  @override
  String get splashSecurityTitle => '开源数据安全';

  @override
  String get splashSecurityFeature1 => '• 数据本地存储，隐私完全自控';

  @override
  String get splashSecurityFeature2 => '• 开源代码透明，安全值得信赖';

  @override
  String get splashSecurityFeature3 => '• 可选云端同步，多设备数据一致';

  @override
  String get splashPreparingRecords => '正在准备你的记录';

  @override
  String get splashSecuritySummary => '本地存储 · 开源透明';

  @override
  String get splashSecurityCaption => '云同步由你选择，数据始终由你掌握';

  @override
  String get splashSecurityLocalTitle => '数据本地存储';

  @override
  String get splashSecurityOpenTitle => '开源代码透明';

  @override
  String get splashSecuritySyncTitle => '可选云端同步';

  @override
  String get splashSecurityFootnote => '无需账号也能开始记录，云端同步由你选择。';

  @override
  String get splashInitializing => '正在初始化数据...';

  @override
  String get ledgersTitle => '账本管理';

  @override
  String get ledgersNew => '新建账本';

  @override
  String get ledgersClear => '清空账单';

  @override
  String ledgersClearMessage(Object name) {
    return '确定要清空账本\"$name\"的所有账单吗？此操作不可恢复。\\n账本本身会保留，仅删除账单数据。';
  }

  @override
  String get ledgerDefaultName => '默认账本';

  @override
  String get ledgersEdit => '编辑账本';

  @override
  String get ledgersDelete => '删除账本';

  @override
  String get ledgersDeleteConfirm => '删除账本';

  @override
  String get ledgersDeleteMessage => '确定要删除该账本及其全部记录吗？此操作不可恢复。\\n若云端存在备份，也会一并删除。';

  @override
  String get ledgersDeleted => '已删除';

  @override
  String get ledgersDeleteFailed => '删除失败';

  @override
  String get ledgersClearTitle => '清空账单';

  @override
  String get ledgersClearSuccess => '账本已清空';

  @override
  String get ledgersDeleteLocal => '仅移除本机副本';

  @override
  String get ledgersDeleteLocalTitle => '仅移除本机副本';

  @override
  String ledgersDeleteLocalMessage(Object name) {
    return '从本机移除「$name」？云端数据会保留，未同步的更改将丢失。再次同步时，此账本可能重新出现。';
  }

  @override
  String get ledgersDeleteLocalSuccess => '已从本机移除账本';

  @override
  String get ledgersName => '名称';

  @override
  String get ledgersDefaultLedgerName => '默认账本';

  @override
  String get ledgersCurrency => '币种';

  @override
  String get ledgersMonthStartDay => '每月起始日';

  @override
  String get ledgersMonthStartDayHint => '统计与预算按该日作为每月周期起点（1-28）';

  @override
  String get ledgersMonthStartDayNatural => '1日（自然月）';

  @override
  String ledgersMonthStartDayValue(int day) {
    return '每月$day日';
  }

  @override
  String get ledgersSelectCurrency => '选择币种';

  @override
  String get ledgersSearchCurrency => '搜索：中文或代码';

  @override
  String get ledgersCreate => '创建';

  @override
  String get ledgersActions => '账本操作';

  @override
  String ledgersRecords(String count) {
    return '笔数：$count';
  }

  @override
  String ledgersBalance(String balance) {
    return '余额：$balance';
  }

  @override
  String get ledgerCardDownloadCloud => '下载云账本';

  @override
  String get ledgersLocal => '本地账本';

  @override
  String get ledgersRemote => '云端账本';

  @override
  String get ledgersEmpty => '暂无账本';

  @override
  String get ledgersRestoreAll => '全部恢复';

  @override
  String ledgersSwitched(String name) {
    return '已切换到账本\"$name\"';
  }

  @override
  String get ledgersDownloadTitle => '下载账本';

  @override
  String ledgersDownloadMessage(String name) {
    return '确认下载账本\"$name\"到本地？';
  }

  @override
  String get ledgersDownloading => '下载中...';

  @override
  String ledgersDownloadSuccess(String name) {
    return '账本\"$name\"下载成功';
  }

  @override
  String get ledgersDownload => '下载';

  @override
  String get ledgersDeleteRemote => '删除云端账本';

  @override
  String get ledgersDeleteRemoteConfirm => '删除云端账本';

  @override
  String ledgersDeleteRemoteMessage(String name) {
    return '确认删除云端账本\"$name\"？此操作不可恢复。';
  }

  @override
  String get ledgersDeleting => '删除中...';

  @override
  String get ledgersDeleteRemoteSuccess => '已删除云端账本';

  @override
  String get ledgersCannotDeleteLastOne => '无法删除最后一个账本';

  @override
  String get ledgersRestoreAllTitle => '批量恢复';

  @override
  String ledgersRestoreAllMessage(int count) {
    return '确认恢复所有云端账本？共 $count 个。';
  }

  @override
  String get ledgersRestoring => '恢复中...';

  @override
  String get ledgersRestoreComplete => '恢复完成';

  @override
  String ledgersRestoreResult(int success, int failed) {
    return '成功: $success，失败: $failed';
  }

  @override
  String get categoryTitle => '分类管理';

  @override
  String get categoryGlobalLibrary => '全局分类库';

  @override
  String get ledgerCategoriesTitle => '账本分类设置';

  @override
  String get ledgerCategoriesEntry => '为每个账本单独选择和排列分类';

  @override
  String get ledgerCategoriesHint => '停用分类不影响历史账单。拖动把手调整自定义顺序。选择「按笔数」或「最近使用」时，记账页自动排序。';

  @override
  String get ledgerCategoriesReset => '恢复全局设置';

  @override
  String get ledgerCategoriesOwnerOnly => '此账本的分类由账本所有者设置。';

  @override
  String get ledgerCategoriesDiscard => '放弃本次修改？';

  @override
  String get ledgerCategoriesDiscardHint => '这个账本尚未保存的分类选择和排序会丢失。';

  @override
  String get ledgerCategoriesConflict => '其他设备已修改这份账本分类设置。要用本次修改覆盖最新设置吗？';

  @override
  String get categoryIconGroupBasic => '基础';

  @override
  String get categoryIconGroupFoodDining => '餐饮美食';

  @override
  String get categoryIconGroupTransportation => '交通出行';

  @override
  String get categoryIconGroupShopping => '购物消费';

  @override
  String get categoryIconGroupHomeLiving => '居住生活';

  @override
  String get categoryIconGroupRenovation => '装修建材';

  @override
  String get categoryIconGroupGroceries => '食材饮品';

  @override
  String get categoryIconGroupTravel => '旅行户外';

  @override
  String get categoryIconGroupFamily => '家庭育儿';

  @override
  String get categoryIconGroupCommunicationDevices => '通讯设备';

  @override
  String get categoryIconGroupEntertainmentLeisure => '娱乐休闲';

  @override
  String get categoryIconGroupHealthMedical => '健康医疗';

  @override
  String get categoryIconGroupEducationLearning => '教育学习';

  @override
  String get categoryIconGroupPetsAnimals => '宠物动物';

  @override
  String get categoryIconGroupClothingBeauty => '服装美容';

  @override
  String get categoryIconGroupOtherMiscellaneous => '其他杂项';

  @override
  String get categoryIconGroupWorkCareer => '工作职业';

  @override
  String get categoryIconGroupFinance => '金融理财';

  @override
  String get categoryIconGroupRewardsGifts => '奖励礼品';

  @override
  String get categoryIconGroupInvestmentReturns => '投资收益';

  @override
  String get categoryIconGroupOtherIncome => '其他收入';

  @override
  String get categoryGenerateDefault => '生成默认分类';

  @override
  String get categoryGenerateDefaultFlat => '一级分类';

  @override
  String get categoryGenerateDefaultHierarchical => '二级分类';

  @override
  String get categoryGenerateDefaultHint => '已有分类会保留，同名的默认分类会跳过。';

  @override
  String categoryGenerateDefaultSuccess(int count) {
    return '已生成 $count 个默认分类';
  }

  @override
  String get categoryGenerateDefaultNoChanges => '默认分类已存在，无需生成';

  @override
  String get categoryGenerateDefaultFailed => '生成默认分类失败，请重试';

  @override
  String get categoryNew => '新建分类';

  @override
  String get categoryExpense => '支出';

  @override
  String get categoryIncome => '收入';

  @override
  String get categoryEmpty => '暂无分类';

  @override
  String get categoryDefault => '默认分类';

  @override
  String get categoryReorderTip => '拖动分类右侧的把手可调整顺序';

  @override
  String categoryLoadFailed(String error) {
    return '加载失败: $error';
  }

  @override
  String get iconPickerTitle => '选择图标';

  @override
  String get iconCategoryTransport => '交通';

  @override
  String get iconCategoryShopping => '购物';

  @override
  String get iconCategoryEntertainment => '娱乐';

  @override
  String get iconCategoryLife => '生活';

  @override
  String get iconCategoryHealth => '健康';

  @override
  String get iconCategoryEducation => '学习';

  @override
  String get iconCategoryWork => '工作';

  @override
  String get iconCategoryFinance => '理财';

  @override
  String get iconCategoryReward => '奖励';

  @override
  String get iconCategoryOther => '其他';

  @override
  String get iconCategoryDining => '餐饮';

  @override
  String get importTitle => '导入账单';

  @override
  String get importBillType => '账单类型';

  @override
  String get importBillTypeGeneric => '通用CSV';

  @override
  String get importBillTypeAlipay => '支付宝';

  @override
  String get importBillTypeWechat => '微信';

  @override
  String get importChooseFile => '选择文件';

  @override
  String get importNoFileSelected => '未选择文件';

  @override
  String get importHint => '提示：请选择一个文件开始导入（支持 CSV/TSV/XLSX）';

  @override
  String get importReading => '读取文件中…';

  @override
  String get importPreparing => '准备中…';

  @override
  String importColumnNumber(Object number) {
    return '第 $number 列';
  }

  @override
  String get importConfirmMapping => '确认映射';

  @override
  String get importCategoryMapping => '分类映射';

  @override
  String get importNoDataParsed => '未解析到任何数据，请返回上一页检查 CSV 内容或分隔符。';

  @override
  String get importFieldDate => '日期';

  @override
  String get importFieldType => '类型';

  @override
  String get importFieldAmount => '金额';

  @override
  String get importFieldCategory => '分类';

  @override
  String get importFieldAccount => '账户';

  @override
  String get importFieldNote => '备注';

  @override
  String get importPreview => '预览：';

  @override
  String importPreviewLimit(Object shown, Object total) {
    return '仅预览前 $shown 行，共 $total 行';
  }

  @override
  String get importCategoryNotSelected => '未选择\"分类\"列，请点击\"上一步\"返回并设置\"分类\"的列，再继续。';

  @override
  String get importCategoryMappingDescription => '请将左侧\"源分类名\"映射到系统内已有分类（或保持原名自动创建/合并）';

  @override
  String get importKeepOriginalName => '保持原名（自动创建/合并）';

  @override
  String importProgress(Object fail, Object ok) {
    return '导入中… 成功 $ok，失败 $fail';
  }

  @override
  String get importCancelImport => '取消导入';

  @override
  String get importCompleteTitle => '导入完成';

  @override
  String get importSelectCategoryFirst => '请先选择\"分类\"列再继续';

  @override
  String get importNextStep => '下一步';

  @override
  String get importPreviousStep => '上一步';

  @override
  String get importStartImport => '开始导入';

  @override
  String get importAutoDetect => '自动';

  @override
  String get importInProgress => '正在导入…';

  @override
  String importProgressDetail(Object done, Object fail, Object ok, Object total) {
    return '已完成：$done/$total，成功 $ok，失败 $fail';
  }

  @override
  String get importBackgroundImport => '后台导入';

  @override
  String get importCancelled => '（已取消）';

  @override
  String importCompleted(Object cancelled, Object fail, Object ok) {
    return '导入完成$cancelled：成功 $ok 条，失败 $fail 条';
  }

  @override
  String importDuplicateTransactions(int count) {
    return '跳过 $count 条已记录的账单';
  }

  @override
  String importSkippedNonTransactionTypes(int count) {
    return '跳过 $count 条非收支记录（债务等）';
  }

  @override
  String importTransactionFailed(Object error) {
    return '导入失败，已回滚所有更改：$error';
  }

  @override
  String importFileOpenError(String error) {
    return '无法打开文件选择器：$error';
  }

  @override
  String get mineTitle => '我的';

  @override
  String get mineReminder => '提醒设置';

  @override
  String get mineImport => '导入数据';

  @override
  String get mineExport => '导出数据';

  @override
  String get mineCloud => '云服务';

  @override
  String get mineUpdate => '检查更新';

  @override
  String get mineLanguageSettings => '语言';

  @override
  String get languageTitle => '语言设置';

  @override
  String get languageChinese => '中文';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageSystemDefault => '跟随系统';

  @override
  String get deleteConfirmTitle => '删除确认';

  @override
  String get deleteConfirmMessage => '确定要删除这条记账吗？';

  @override
  String get mineSlogan => '蜜蜂记账，一笔一蜜';

  @override
  String get mineDisplayNameEditTitle => '设置昵称';

  @override
  String get mineDisplayNameHint => '输入昵称';

  @override
  String get mineDisplayNameSaved => '昵称已更新';

  @override
  String get mineGreetingMorning => '早上好';

  @override
  String get mineGreetingNoon => '中午好';

  @override
  String get mineGreetingAfternoon => '下午好';

  @override
  String get mineGreetingEvening => '晚上好';

  @override
  String get mineGreetingNight => '夜深了';

  @override
  String mineGreetingNamed(String greeting, String name) {
    return '$greeting，$name';
  }

  @override
  String get mineProfileEditTitle => '编辑资料';

  @override
  String get headerSkinTitle => '皮肤';

  @override
  String get headerSkinSubtitle => '跟随主题色,叠在头部之上';

  @override
  String get headerSkinGroupBasic => '基础';

  @override
  String get headerSkinGroupAnniversary => '周年纪念';

  @override
  String get headerSkinGroupGradient => '渐变';

  @override
  String get headerSkinGroupScene => '场景';

  @override
  String get headerSkinGroupPattern => '图案';

  @override
  String get headerSkinGroupGeometric => '几何艺术';

  @override
  String get headerSkinNone => '纯色';

  @override
  String get headerSkinAnniversary => '一岁星座';

  @override
  String get headerSkinAnnivCake => '周年蛋糕';

  @override
  String get headerSkinTabAll => '全部';

  @override
  String get headerSkinTabAnimated => '动态';

  @override
  String get headerSkinTabStatic => '静态';

  @override
  String get headerSkinAnimatedBadge => '动';

  @override
  String get headerSkinFixedPalette => '自带配色';

  @override
  String personalizeLockedBySkin(String skin) {
    return '当前皮肤「$skin」自带配色,主题色已随皮肤设定,暂不可更改。换回其它皮肤即可恢复你原来的颜色。';
  }

  @override
  String get personalizeFixedSkinAction => '换皮肤';

  @override
  String get headerSkinAurora => '极光';

  @override
  String get headerSkinMountains => '山峦';

  @override
  String get headerSkinBokeh => '光斑';

  @override
  String get headerSkinWaves => '波浪';

  @override
  String get headerSkinSunset => '日落';

  @override
  String get headerSkinClouds => '云朵';

  @override
  String get headerSkinExample => '示例';

  @override
  String get headerSkinHoneycomb => '蜂巢';

  @override
  String get headerSkinStarry => '星河';

  @override
  String get headerSkinStripes => '斜纹';

  @override
  String get headerSkinSkyline => '城市';

  @override
  String get headerSkinSakura => '樱花';

  @override
  String get headerSkinMeteor => '流星';

  @override
  String get headerSkinMemphis => '孟菲斯';

  @override
  String get headerSkinSilk => '丝带';

  @override
  String get headerSkinBubbles => '气泡';

  @override
  String get headerSkinGalaxy => '星系';

  @override
  String get headerSkinLowPoly => '低多边形';

  @override
  String get headerSkinPrism => '棱镜';

  @override
  String get headerSkinTerrazzo => '水磨石';

  @override
  String get mineAvatarTitle => '头像设置';

  @override
  String get mineAvatarFromGallery => '从相册选择';

  @override
  String get mineAvatarFromCamera => '拍照';

  @override
  String get mineAvatarDelete => '删除头像';

  @override
  String get annualInviteName => '一笔一光年';

  @override
  String get annualInviteDay => '你点亮了 1 天';

  @override
  String annualInviteYear(String year) {
    return '$year 年度账单';
  }

  @override
  String annualInviteDays(String days) {
    return '你点亮了 $days 天';
  }

  @override
  String annualInviteEntries(String entries) {
    return '你记下的 $entries 笔收支，连成了星图。';
  }

  @override
  String get annualInviteShort => '每一笔，都是一颗星';

  @override
  String get annualInviteOne => '这一笔，也值得记住';

  @override
  String get annualInviteQuiet => '你的年度星图已就绪';

  @override
  String get annualInvitePrivacy => '回顾这一年，金额默认隐藏。';

  @override
  String annualInviteStart(String year) {
    return '进入我的 $year';
  }

  @override
  String get annualInviteMute => '以后不再提醒我看年报';

  @override
  String get annualInviteMuted => '已关闭今后的年报提醒';

  @override
  String get annualInviteSetting => '跨年时提醒我查看年报';

  @override
  String get annualInviteUndo => '撤销';

  @override
  String get annualInviteOpen => '查看';

  @override
  String get annualInviteClose => '收起本年度提示条';

  @override
  String get annualInviteFailed => '年报暂时没能打开';

  @override
  String get annualInviteRetry => '重新加载';

  @override
  String get annualInviteReturn => '返回';

  @override
  String get annualInviteWait => '正在点亮星图…';

  @override
  String get annualStoryTitle => '一笔一光年';

  @override
  String get annualStoryFailed => '暂时无法打开沉浸版，请重试。';

  @override
  String get annualReportTitle => '年度账单';

  @override
  String annualReportSubtitle(int year) {
    return '回顾你的$year年财务足迹';
  }

  @override
  String get annualReportEntrySubtitle => '生成专属年度报告，分享你的记账故事';

  @override
  String annualReportNoData(int year) {
    return '暂无$year年数据';
  }

  @override
  String get annualReportPage1Title => '年度总览';

  @override
  String annualReportPage1Subtitle(int year) {
    return '$year年记账之旅';
  }

  @override
  String get annualReportTotalDays => '记账天数';

  @override
  String get annualReportTotalRecords => '记账笔数';

  @override
  String get annualReportTotalIncome => '总收入';

  @override
  String get annualReportTotalExpense => '总支出';

  @override
  String get annualReportNetSavings => '年度结余';

  @override
  String get annualReportPage2Title => '支出分析';

  @override
  String get annualReportPage2Subtitle => '你的钱花在哪了';

  @override
  String get annualReportPage3Title => '月度趋势';

  @override
  String get annualReportPage3Subtitle => '12个月的收支变化';

  @override
  String get annualReportHighestMonth => '支出最高月份';

  @override
  String get annualReportLowestMonth => '支出最低月份';

  @override
  String get annualReportPage4Title => '特别时刻';

  @override
  String get annualReportPage4Subtitle => '那些值得铭记的账单';

  @override
  String get annualReportLargestExpense => '年度最大支出';

  @override
  String get annualReportLargestIncome => '年度最大收入';

  @override
  String get annualReportFirstRecord => '第一笔记录';

  @override
  String get annualReportPage5Title => '年度成就';

  @override
  String get annualReportPage5Subtitle => '你的记账成就徽章';

  @override
  String get annualReportAchievementConsistent => '持之以恒';

  @override
  String annualReportAchievementConsistentDesc(int days) {
    return '连续记账超过$days天';
  }

  @override
  String get annualReportAchievementSaver => '精打细算';

  @override
  String get annualReportAchievementSaverDesc => '年度结余为正';

  @override
  String get annualReportAchievementDetail => '明察秋毫';

  @override
  String annualReportAchievementDetailDesc(int count) {
    return '记账笔数超过$count笔';
  }

  @override
  String get annualReportShareButton => '生成分享海报';

  @override
  String get annualReportGenerating => '正在生成年度报告...';

  @override
  String get annualReportSaveSuccess => '年度报告海报已保存';

  @override
  String get sharePosterAppName => '蜜蜂记账';

  @override
  String get sharePosterSlogan => '一笔一蜜，记录美好生活';

  @override
  String get appPromoTagOpenSource => '开源';

  @override
  String get appPromoTagFree => '免费';

  @override
  String get appPromoFooterText => '让每一笔都有迹可循';

  @override
  String userProfileJourneyYears(int years) {
    return '记账达人 $years 年';
  }

  @override
  String get userProfileJourneyOneYear => '记账满一年';

  @override
  String get userProfileJourneyHalfYear => '坚持记账半年';

  @override
  String get userProfileJourneyThreeMonths => '记账三个月';

  @override
  String get userProfileJourneyOneMonth => '记账满一个月';

  @override
  String get userProfileJourneyOneWeek => '记账一周';

  @override
  String get userProfileJourneyStart => '开始记账之旅';

  @override
  String get userProfileDailyAverage => '日均记账';

  @override
  String get sharePosterSave => '保存到相册';

  @override
  String get sharePosterShare => '分享';

  @override
  String get sharePosterHideIncome => '隐藏收入';

  @override
  String get sharePosterShowIncome => '显示收入';

  @override
  String get sharePosterSaveSuccess => '已保存到相册';

  @override
  String get shareGuidanceCopied => '文案已复制';

  @override
  String get sharePosterSaveFailed => '保存失败';

  @override
  String get sharePosterPermissionDenied => '相册权限被拒绝，请在设置中开启';

  @override
  String get sharePosterGenerating => '生成中...';

  @override
  String get sharePosterGenerateFailed => '生成海报失败，请重试';

  @override
  String get sharePosterNoLedger => '请先选择一个账本';

  @override
  String get sharePosterYearTitle => '我的记账年度报告';

  @override
  String get sharePosterYearSubtitle => '用数据记录生活 用理性规划未来';

  @override
  String get sharePosterLedgerTitle => '账本统计报告';

  @override
  String get sharePosterRecordDays => '记账天数';

  @override
  String get sharePosterRecordCount => '记账笔数';

  @override
  String get sharePosterTotalExpense => '总支出';

  @override
  String get sharePosterTotalIncome => '总收入';

  @override
  String get sharePosterYearBalance => '年度结余';

  @override
  String get sharePosterYearDeficit => '年度赤字';

  @override
  String get sharePosterBalance => '总结余';

  @override
  String get sharePosterAvgMonthlyExpense => '月均支出';

  @override
  String get sharePosterAvgMonthlyIncome => '月均收入';

  @override
  String get sharePosterAvgDailyExpense => '日均支出';

  @override
  String get sharePosterMaxExpenseMonth => '支出最高月份';

  @override
  String get sharePosterTopExpense => 'TOP 3 支出';

  @override
  String get sharePosterLedgerName => '账本名称';

  @override
  String get sharePosterUnitDay => '天';

  @override
  String get sharePosterUnitCount => '笔';

  @override
  String get sharePosterUnitYuan => '元';

  @override
  String userProfilePosterStartDate(String date) {
    return '记账始于 $date';
  }

  @override
  String get userProfilePosterRecordDays => '记账天数';

  @override
  String get userProfilePosterDaysUnit => '天';

  @override
  String get userProfilePosterRecordCount => '记账笔数';

  @override
  String get userProfilePosterCountUnit => '笔';

  @override
  String get userProfilePosterLedgerCount => '账本数量';

  @override
  String get userProfilePosterLedgerUnit => '本';

  @override
  String get mineDaysCount => '记账天数';

  @override
  String get mineTotalRecords => '总笔数';

  @override
  String get mineCurrentBalance => '账本结余';

  @override
  String get mineCloudService => '云服务';

  @override
  String get mineCloudServiceLoading => '加载中…';

  @override
  String get mineCloudServiceOffline => '默认模式 (离线)';

  @override
  String get mineCloudServiceCustom => '自定义 Supabase';

  @override
  String get mineCloudServiceWebDAV => '自定义云服务 (WebDAV)';

  @override
  String get mineSyncTitle => '同步';

  @override
  String get mineSyncNotLoggedIn => '未登录';

  @override
  String get mineSyncNotConfigured => '未配置云端';

  @override
  String get mineSyncNoRemote => '云端暂无数据';

  @override
  String mineSyncInSync(Object count) {
    return '已同步 (本地$count条)';
  }

  @override
  String get mineSyncInSyncSimple => '已同步';

  @override
  String mineSyncLocalNewer(Object count) {
    return '本地有更新 (本地$count条, 建议上传)';
  }

  @override
  String get mineSyncLocalNewerSimple => '本地有更新';

  @override
  String get mineSyncCloudNewer => '云端有更新 (建议下载同步)';

  @override
  String get mineSyncCloudNewerSimple => '云端有更新';

  @override
  String get mineSyncDifferent => '本地与云端有差异，建议下载对比';

  @override
  String get mineSyncError => '状态获取失败';

  @override
  String get mineSyncDetailTitle => '同步状态详情';

  @override
  String mineSyncLocalRecords(Object count) {
    return '本地记录数: $count';
  }

  @override
  String mineSyncCloudRecords(Object count) {
    return '云端记录数: $count';
  }

  @override
  String mineSyncCloudLatest(Object time) {
    return '云端最新记账时间: $time';
  }

  @override
  String mineSyncLocalFingerprint(Object fingerprint) {
    return '本地指纹: $fingerprint';
  }

  @override
  String mineSyncCloudFingerprint(Object fingerprint) {
    return '云端指纹: $fingerprint';
  }

  @override
  String mineSyncMessage(Object message) {
    return '说明: $message';
  }

  @override
  String get mineUploadTitle => '上传';

  @override
  String get mineUploadNeedLogin => '需登录';

  @override
  String get mineUploadNeedCloudService => '仅限云服务模式可用';

  @override
  String get mineUploadInProgress => '正在上传中…';

  @override
  String get mineUploadRefreshing => '刷新中…';

  @override
  String get mineUploadSynced => '已同步';

  @override
  String get mineUploadSuccess => '已上传';

  @override
  String get mineUploadSuccessMessage => '当前账本已同步到云端';

  @override
  String get mineDownloadTitle => '下载同步';

  @override
  String get mineDownloadNeedCloudService => '仅限云服务模式可用';

  @override
  String get mineDownloadComplete => '同步完成';

  @override
  String mineDownloadResult(Object inserted) {
    return '新增 $inserted 笔账单';
  }

  @override
  String get mineLoginTitle => '登录';

  @override
  String get mineLoginSubtitle => '仅在同步时需要';

  @override
  String get cloudReloginTitle => '重新登录';

  @override
  String get cloudReloginSuccess => '已重新登录';

  @override
  String get cloudReloginFailed => '重新登录失败';

  @override
  String get mineLoggedInEmail => '已登录';

  @override
  String get mineLogoutSubtitle => '点击可退出登录';

  @override
  String get mineLogoutConfirmTitle => '退出登录';

  @override
  String get mineLogoutConfirmMessage => '确定要退出当前账号登录吗？\n退出后将无法使用云同步功能。';

  @override
  String get mineLogoutButton => '退出';

  @override
  String get mineAutoSyncTitle => '自动同步账本';

  @override
  String get mineAutoSyncSubtitle => '记账后自动上传到云端';

  @override
  String get mineAutoSyncNeedLogin => '需登录后可开启';

  @override
  String get mineImportProgressTitle => '后台导入中…';

  @override
  String mineImportProgressSubtitle(Object done, Object fail, Object ok, Object total) {
    return '进度：$done/$total，成功 $ok，失败 $fail';
  }

  @override
  String get mineImportCompleteTitle => '导入完成';

  @override
  String get mineCategoryManagement => '分类管理';

  @override
  String get mineCategoryManagementSubtitle => '编辑自定义分类';

  @override
  String get mineCategoryMigration => '分类迁移';

  @override
  String get mineCategoryMigrationSubtitle => '将分类数据迁移到其他分类';

  @override
  String get mineRecurringTransactions => '周期账单';

  @override
  String get mineRecurringTransactionsSubtitle => '管理周期性账单';

  @override
  String get mineReminderSettings => '记账提醒';

  @override
  String get mineReminderSettingsSubtitle => '设置每日记账提醒';

  @override
  String get minePersonalize => '个性装扮';

  @override
  String get mineDisplayScale => '显示缩放';

  @override
  String get mineDisplayScaleSubtitle => '调整文字和界面元素大小';

  @override
  String get mineCheckUpdate => '检测更新';

  @override
  String get mineCheckUpdateSubtitle => '正在检查最新版本';

  @override
  String get mineUpdateDownload => '下载更新';

  @override
  String get mineFeedback => '问题反馈';

  @override
  String get mineFeedbackSubtitle => '提交问题或建议';

  @override
  String get feedbackChooseType => '选择反馈类型';

  @override
  String get feedbackBug => 'Bug 报告';

  @override
  String get feedbackQuestion => '使用问题';

  @override
  String get feedbackFeature => '功能请求';

  @override
  String get feedbackBugHint => '报告崩溃、报错或异常结果';

  @override
  String get feedbackQuestionHint => '询问现有功能的使用方法';

  @override
  String get feedbackFeatureHint => '提出新功能或改进建议';

  @override
  String get mineHelp => '使用帮助';

  @override
  String get helpCenterOpenInBrowser => '在浏览器中打开';

  @override
  String get helpCenterLoadFailed => '加载失败，请检查网络';

  @override
  String get helpCenterRetry => '重试';

  @override
  String get mineHelpSubtitle => '查看使用文档和常见问题';

  @override
  String get mineSupportAuthor => '给项目 Star ⭐️';

  @override
  String mineSupportAuthorSubtitle(String count) {
    return '开源免费，已有 $count 人 Star';
  }

  @override
  String get githubStarGuideTitle => '如何给项目 Star';

  @override
  String get githubStarGuideContent => '点击下方按钮打开 GitHub 页面后，点击图中标注的位置即可完成 Star';

  @override
  String get githubStarGuideButton => '前往 GitHub';

  @override
  String get categoryEditTitle => '编辑分类';

  @override
  String get categoryNewTitle => '新建分类';

  @override
  String get categoryDetailTooltip => '分类详情';

  @override
  String get categoryMigrationTooltip => '分类迁移';

  @override
  String get categoryMigrationTitle => '分类迁移';

  @override
  String get categoryMigrationDescription => '分类迁移说明';

  @override
  String get categoryMigrationDescriptionContent => '• 将指定分类的所有交易记录迁移到另一个分类\n• 迁移后，原分类的交易数据将全部转移到目标分类\n• 此操作不可撤销，请谨慎选择';

  @override
  String get categoryMigrationTypeLabel => '选择类型';

  @override
  String get categoryMigrationFromLabel => '迁出分类';

  @override
  String get categoryMigrationFromHint => '选择要迁出的分类';

  @override
  String get categoryMigrationToLabel => '迁入分类';

  @override
  String get categoryMigrationToHint => '选择迁入的分类';

  @override
  String get categoryMigrationToHintFirst => '请先选择迁出分类';

  @override
  String get categoryMigrationStartButton => '开始迁移';

  @override
  String get categoryMigrationCannotTitle => '无法迁移';

  @override
  String get categoryMigrationCannotMessage => '选择的分类无法进行迁移，请检查分类状态。';

  @override
  String get categoryExpenseType => '支出分类';

  @override
  String get categoryIncomeType => '收入分类';

  @override
  String get categoryDefaultTitle => '默认分类';

  @override
  String get categoryNameLabel => '分类名称';

  @override
  String get categoryNameHint => '请输入分类名称';

  @override
  String get categoryNameRequired => '请输入分类名称';

  @override
  String get categoryNameTooLong => '分类名称不能超过10个字';

  @override
  String get categoryNameDuplicate => '分类名称已存在';

  @override
  String get categoryIconLabel => '分类图标';

  @override
  String get categoryCustomIconTitle => '自定义图标';

  @override
  String get categoryCustomIconTapToSelect => '点击选择图片';

  @override
  String get categoryCustomIconTapToChange => '点击更换图片';

  @override
  String get categoryCustomIconError => '选择图片时出错';

  @override
  String get categoryCustomIconRequired => '请选择自定义图标图片';

  @override
  String get categoryCustomIconCrop => '裁剪图标';

  @override
  String get categoryDangerousOperations => '危险操作';

  @override
  String get categoryDeleteTitle => '删除分类';

  @override
  String get categoryDeleteSubtitle => '删除后无法恢复';

  @override
  String get categorySaveError => '保存失败';

  @override
  String categoryUpdated(Object name) {
    return '分类\"$name\"已更新';
  }

  @override
  String categoryCreated(Object name) {
    return '分类\"$name\"已创建';
  }

  @override
  String get categoryCannotDelete => '无法删除';

  @override
  String categoryCannotDeleteMessage(int count) {
    return '该分类下还有 $count 笔交易记录，请先处理这些记录。';
  }

  @override
  String get categoryShare => '分享分类';

  @override
  String get categoryImport => '导入分类';

  @override
  String get categoryClearUnused => '清空未使用分类';

  @override
  String get categoryClearUnusedTitle => '清空未使用分类';

  @override
  String categoryClearUnusedMessage(int count) {
    return '确定要删除 $count 个未使用的分类吗？此操作无法撤销。';
  }

  @override
  String get categoryClearUnusedListTitle => '将被删除的分类：';

  @override
  String get categoryClearUnusedEmpty => '没有未使用的分类';

  @override
  String categoryClearUnusedSuccess(int count) {
    return '已删除 $count 个分类';
  }

  @override
  String get categoryClearUnusedFailed => '清空失败';

  @override
  String get categoryShareScopeTitle => '选择分享范围';

  @override
  String get categoryShareScopeExpense => '仅支出分类';

  @override
  String get categoryShareScopeIncome => '仅收入分类';

  @override
  String get categoryShareScopeAll => '全部分类';

  @override
  String categoryShareSuccess(Object path) {
    return '已保存到 $path';
  }

  @override
  String get categoryShareSubject => 'BeeCount 分类配置';

  @override
  String get categoryShareFailed => '分享失败';

  @override
  String get categoryImportInvalidFile => '请选择分类包文件（.zip）';

  @override
  String get categoryImportModeTitle => '选择导入模式';

  @override
  String get categoryImportModeMerge => '合并';

  @override
  String get categoryImportModeMergeDesc => '保留现有分类，新增不存在的';

  @override
  String get categoryImportModeOverwrite => '覆盖';

  @override
  String get categoryImportModeOverwriteDesc => '清空未使用分类后导入';

  @override
  String get categoryImportSuccess => '导入成功';

  @override
  String categoryImportSuccessDetail(int imported, int skipped, int icons) {
    return '已导入 $imported 个分类，跳过 $skipped 个，导入 $icons 个图标';
  }

  @override
  String get categoryImportFailed => '导入失败';

  @override
  String get categoryDeleteConfirmTitle => '删除分类';

  @override
  String categoryDeleteConfirmMessage(Object name) {
    return '确定要删除分类\"$name\"吗？此操作无法撤销。';
  }

  @override
  String get categoryDeleteError => '删除失败';

  @override
  String categoryDeleted(Object name) {
    return '分类\"$name\"已删除';
  }

  @override
  String get categoryManageChildren => '管理';

  @override
  String get categorySubCategoryTitle => '二级分类';

  @override
  String get categorySubCategoryDescriptionEnabled => '此分类属于某个一级分类';

  @override
  String get categorySubCategoryDescriptionDisabled => '此分类为独立的一级分类';

  @override
  String get categoryParentCategoryTitle => '父分类';

  @override
  String get categoryParentCategoryHint => '请选择父分类';

  @override
  String get categorySelectParentTitle => '选择父分类';

  @override
  String categorySubCategoryCreated(Object name) {
    return '已添加二级分类：$name';
  }

  @override
  String get categoryParentRequired => '请选择父分类';

  @override
  String get categoryParentRequiredTitle => '错误';

  @override
  String get categoryExpenseList => '餐饮-交通-购物-娱乐-居家-家庭-通讯-水电-住房-医疗-教育-宠物-运动-数码-旅行-烟酒-母婴-美容-维修-社交-学习-汽车-打车-地铁-外卖-物业-停车-捐赠-送礼-纳税-饮料-服装-零食-发红包-水果-游戏-书-爱人-装修-日用品-彩票-股票-社保-快递-工作';

  @override
  String get categoryIncomeList => '工资-理财-收红包-奖金-报销-兼职-收礼-利息-退款-投资收益-二手转卖-社会保障-退税退费-公积金';

  @override
  String get categoryExpenseDining => '餐饮-早餐-午餐-晚餐-美团外卖-饿了么外卖-京东外卖-餐厅-美食';

  @override
  String get categoryExpenseSnacks => '零食-饼干-薯片-糖果-巧克力-坚果';

  @override
  String get categoryExpenseFruit => '水果-苹果-香蕉-橙子-葡萄-西瓜-其他水果';

  @override
  String get categoryExpenseBeverage => '饮品-奶茶-咖啡-果汁-汽水-矿泉水';

  @override
  String get categoryExpensePastry => '糕点-蛋糕-面包-甜点-曲奇';

  @override
  String get categoryExpenseCooking => '做饭食材-蔬菜-肉类-水产-调料-粮油';

  @override
  String get categoryExpenseShopping => '购物-服装-鞋帽-包包-配饰-日用百货';

  @override
  String get categoryExpensePets => '宠物-宠物食品-宠物用品-宠物医疗-宠物美容';

  @override
  String get categoryExpenseTransport => '交通-地铁-公交-出租车-网约车-停车费-加油';

  @override
  String get categoryExpenseCar => '汽车-汽车保养-汽车维修-汽车保险-洗车-违章罚款';

  @override
  String get categoryExpenseClothing => '服饰-上衣-裤子-裙子-鞋子-服饰配件';

  @override
  String get categoryExpenseDailyGoods => '日用品-洗护用品-纸品-清洁用品-厨房用品';

  @override
  String get categoryExpenseEducation => '教育-学费-培训费-书籍-文具-办公用品';

  @override
  String get categoryExpenseInvestLoss => '投资亏损-股票亏损-基金亏损-其他投资亏损';

  @override
  String get categoryExpenseEntertainment => '娱乐-电影-KTV-游乐场-酒吧-其他娱乐';

  @override
  String get categoryExpenseGame => '游戏-游戏充值-游戏装备-游戏会员';

  @override
  String get categoryExpenseHealthProducts => '保健品-维生素-保健食品-营养品';

  @override
  String get categoryExpenseSubscription => '订阅服务-视频会员-音乐会员-云存储-其他订阅';

  @override
  String get categoryExpenseSports => '运动-健身房-运动装备-运动课程-户外活动';

  @override
  String get categoryExpenseHousing => '住房-房租-物业费-房贷-装修';

  @override
  String get categoryExpenseHome => '居家-家具-家电-装饰品-床上用品';

  @override
  String get categoryExpenseBeauty => '美容-护肤品-化妆品-美容美发-美甲';

  @override
  String get categoryIncomeSalary => '工资-基本工资-绩效奖金-年终奖-加班费';

  @override
  String get categoryIncomeInvestment => '理财-基金收益-股票分红-理财产品-其他理财';

  @override
  String get categoryIncomeRedPacket => '红包-节日红包-生日红包-随礼回礼';

  @override
  String get categoryIncomeBonus => '奖金-年度奖金-季度奖-项目奖金-其他奖金';

  @override
  String get categoryIncomeReimbursement => '报销-差旅报销-餐费报销-其他报销';

  @override
  String get categoryIncomePartTime => '兼职-兼职收入-外快';

  @override
  String get categoryIncomeGift => '礼金-结婚礼金-生日礼金-其他礼金';

  @override
  String get categoryIncomeInterest => '利息-银行利息-其他利息';

  @override
  String get categoryIncomeRefund => '退款-购物退款-服务退款-其他退款';

  @override
  String get categoryIncomeInvestIncome => '投资收益-股票收益-基金投资-其他投资收益';

  @override
  String get categoryIncomeSecondHand => '二手交易-闲置物品-二手商品';

  @override
  String get categoryIncomeSocialBenefit => '社会福利-失业保险-生育津贴-其他补贴';

  @override
  String get categoryIncomeTaxRefund => '退税-个税退税-其他退费';

  @override
  String get categoryIncomeProvidentFund => '公积金-公积金提取-公积金利息';

  @override
  String get personalizeTitle => '主题色';

  @override
  String get personalizeSubtitle => '选择或自定义应用主题色';

  @override
  String get personalizeCustomColor => '选择自定义颜色';

  @override
  String get personalizeCustomTitle => '自定义';

  @override
  String personalizeHue(Object value) {
    return '色相 ($value°)';
  }

  @override
  String personalizeSaturation(Object value) {
    return '饱和度 ($value%)';
  }

  @override
  String personalizeBrightness(Object value) {
    return '亮度 ($value%)';
  }

  @override
  String get personalizeSelectColor => '选择此颜色';

  @override
  String get appearanceThemeMode => '外观模式';

  @override
  String get appearanceSystemPalette => '跟随系统配色';

  @override
  String get appearanceSystemPaletteDescription => '背景和选中状态使用安卓系统配色，保留主题色和收支颜色';

  @override
  String get appearanceThemeModeSystem => '跟随系统';

  @override
  String get appearanceThemeModeLight => '亮色模式';

  @override
  String get appearanceThemeModeDark => '暗黑模式';

  @override
  String get appearanceDarkModePattern => '暗黑模式头部图案';

  @override
  String get appearancePatternNone => '无';

  @override
  String get appearancePatternIcons => '图标平铺';

  @override
  String get appearancePatternParticles => '粒子星星';

  @override
  String get appearancePatternHoneycomb => '蜂巢六边形';

  @override
  String get appearanceAmountFormat => '余额显示格式';

  @override
  String get appearanceAmountFormatFull => '完整金额';

  @override
  String get appearanceAmountFormatFullDesc => '显示完整金额，如 123,456.78';

  @override
  String get appearanceAmountFormatCompact => '简洁显示';

  @override
  String get appearanceAmountFormatCompactDesc => '大金额缩写，如 12.3万（仅对账户余额生效）';

  @override
  String get appearanceSkinAnimation => '皮肤动效';

  @override
  String get appearanceSkinAnimationDesc => '关闭后动态皮肤停在静止画面，更省电';

  @override
  String get appearanceShowTransactionTime => '显示交易时间';

  @override
  String get appearanceShowTransactionTimeDesc => '在账单列表显示已有的交易时间';

  @override
  String get appearanceNoteDisplay => '备注显示方式';

  @override
  String get appearanceNoteDisplayCategory => '分类优先';

  @override
  String get appearanceNoteDisplayCategoryDesc => '显示分类名,备注以括号附在后面';

  @override
  String get appearanceNoteDisplayNote => '备注优先';

  @override
  String get appearanceNoteDisplayNoteDesc => '有备注时显示备注,无备注时显示分类名';

  @override
  String get appearanceNoteHistory => '历史备注';

  @override
  String get appearanceNoteHistoryScope => '展示范围';

  @override
  String get appearanceNoteHistoryScopeAllCategories => '全部分类';

  @override
  String get appearanceNoteHistoryScopeCurrentCategory => '当前分类';

  @override
  String get appearanceNoteHistorySort => '排序方式';

  @override
  String get appearanceNoteHistorySortFrequency => '使用频次';

  @override
  String get appearanceNoteHistorySortRecent => '最近使用';

  @override
  String get appearanceNoteHistoryLimit => '显示数量';

  @override
  String get appearanceNoteHistoryLimitHint => '可设置 1 至 100 条';

  @override
  String get appearanceNoteHistoryLimitInvalid => '请输入 1 至 100 的整数';

  @override
  String get appearanceColorScheme => '收支颜色方案';

  @override
  String get appearanceColorSchemeOn => '红色收入 · 绿色支出';

  @override
  String get appearanceColorSchemeOff => '红色支出 · 绿色收入';

  @override
  String get appearanceColorSchemeOnDesc => '红色表示收入，绿色表示支出';

  @override
  String get appearanceColorSchemeOffDesc => '红色表示支出，绿色表示收入';

  @override
  String fontSettingsCurrentScale(Object scale) {
    return '当前缩放：x$scale';
  }

  @override
  String get fontSettingsPreview => '实时预览';

  @override
  String get fontSettingsPreviewText => '今天吃饭花了 23.50 元，记一笔；\n本月已记账 45 天，共 320 条记录；\n坚持就是胜利！';

  @override
  String fontSettingsCurrentLevel(Object level, Object scale) {
    return '当前档位：$level  (倍率 x$scale)';
  }

  @override
  String get fontSettingsQuickLevel => '快速档位';

  @override
  String get fontSettingsCustomAdjust => '自定义调整';

  @override
  String get fontSettingsDescription => '说明：此设置确保所有设备在1.0倍时显示效果一致，设备差异已自动补偿；调整数值可在一致基础上进行个性化缩放。';

  @override
  String get fontSettingsExtraSmall => '极小';

  @override
  String get fontSettingsVerySmall => '很小';

  @override
  String get fontSettingsSmall => '较小';

  @override
  String get fontSettingsStandard => '标准';

  @override
  String get fontSettingsLarge => '较大';

  @override
  String get fontSettingsBig => '大';

  @override
  String get fontSettingsVeryBig => '很大';

  @override
  String get fontSettingsExtraBig => '极大';

  @override
  String get fontSettingsMoreStyles => '更多风格';

  @override
  String get fontSettingsPageTitle => '页面标题';

  @override
  String get fontSettingsBlockTitle => '区块标题';

  @override
  String get fontSettingsBodyExample => '正文示例';

  @override
  String get fontSettingsLabelExample => '标签说明';

  @override
  String get fontSettingsStrongNumber => '强调数字';

  @override
  String get fontSettingsListTitle => '列表项标题';

  @override
  String get fontSettingsListSubtitle => '辅助说明文本';

  @override
  String get fontSettingsScreenInfo => '屏幕适配信息';

  @override
  String get fontSettingsScreenDensity => '屏幕密度';

  @override
  String get fontSettingsScreenWidth => '屏幕宽度';

  @override
  String get fontSettingsDeviceScale => '设备缩放';

  @override
  String get fontSettingsUserScale => '用户缩放';

  @override
  String get fontSettingsFinalScale => '最终缩放';

  @override
  String get fontSettingsBaseDevice => '基准设备';

  @override
  String get fontSettingsRecommendedScale => '推荐缩放';

  @override
  String get fontSettingsYes => '是';

  @override
  String get fontSettingsNo => '否';

  @override
  String get fontSettingsScaleExample => '此方框和间距会根据设备自动缩放';

  @override
  String get fontSettingsPreciseAdjust => '精确调整';

  @override
  String get fontSettingsResetTo1x => '重置到1.0x';

  @override
  String get fontSettingsAdaptBase => '适配基准';

  @override
  String get reminderTitle => '记账提醒';

  @override
  String get reminderSubtitle => '设置每日记账提醒时间';

  @override
  String get reminderDailyTitle => '每日记账提醒';

  @override
  String get reminderDailySubtitle => '开启后将在指定时间提醒您记账';

  @override
  String get reminderDailyBody => '别忘了记录今天的收支哦 💰';

  @override
  String get reminderTimeTitle => '提醒时间';

  @override
  String get commonSelectTime => '选择时间';

  @override
  String get reminderTestNotification => '发送测试通知';

  @override
  String get reminderTestSent => '测试通知已发送';

  @override
  String get reminderTestTitle => '测试通知';

  @override
  String get reminderTestBody => '这是一条测试通知，点击查看效果';

  @override
  String get reminderCheckBattery => '检查电池优化状态';

  @override
  String get reminderBatteryStatus => '电池优化状态';

  @override
  String reminderManufacturer(Object value) {
    return '设备制造商: $value';
  }

  @override
  String reminderModel(Object value) {
    return '设备型号: $value';
  }

  @override
  String reminderAndroidVersion(Object value) {
    return 'Android版本: $value';
  }

  @override
  String get reminderBatteryIgnored => '电池优化状态: 已忽略 ✅';

  @override
  String get reminderBatteryNotIgnored => '电池优化状态: 未忽略 ⚠️';

  @override
  String get reminderBatteryAdvice => '建议关闭电池优化以确保通知正常工作';

  @override
  String get reminderCheckChannel => '检查通知渠道设置';

  @override
  String get reminderChannelStatus => '通知渠道状态';

  @override
  String get reminderChannelEnabled => '渠道启用: 是 ✅';

  @override
  String get reminderChannelDisabled => '渠道启用: 否 ❌';

  @override
  String reminderChannelImportance(Object value) {
    return '重要性: $value';
  }

  @override
  String get reminderChannelSoundOn => '声音: 开启 🔊';

  @override
  String get reminderChannelSoundOff => '声音: 关闭 🔇';

  @override
  String get reminderChannelVibrationOn => '震动: 开启 📳';

  @override
  String get reminderChannelVibrationOff => '震动: 关闭';

  @override
  String get reminderChannelDndBypass => '勿扰模式: 可绕过';

  @override
  String get reminderChannelDndNoBypass => '勿扰模式: 不可绕过';

  @override
  String get reminderChannelAdvice => '⚠️ 建议设置：';

  @override
  String get reminderChannelAdviceImportance => '• 重要性：紧急或高';

  @override
  String get reminderChannelAdviceSound => '• 开启声音和震动';

  @override
  String get reminderChannelAdviceBanner => '• 允许横幅通知';

  @override
  String get reminderChannelAdviceXiaomi => '• 小米手机需单独设置每个渠道';

  @override
  String get reminderChannelGood => '✅ 通知渠道配置良好';

  @override
  String get reminderOpenAppSettings => '打开应用设置';

  @override
  String get reminderAppSettingsMessage => '请在设置中允许通知、关闭电池优化';

  @override
  String get reminderDescription => '提示：开启记账提醒后，系统会在每天指定时间发送通知提醒您记录收支。';

  @override
  String get reminderIOSInstructions => '🍎 iOS通知设置：\n• 设置 > 通知 > 蜜蜂记账\n• 开启\"允许通知\"\n• 设置通知样式：横幅或提醒\n• 开启声音和震动\n\n⚠️ 重要提示：\n• iOS本地通知依赖应用进程\n• 请勿在任务管理器中划掉应用\n• 应用在后台或前台时通知正常\n• 完全关闭应用会导致通知失效\n\n💡 使用建议：\n• 日常使用后直接按Home键退出\n• iOS会自动管理后台应用\n• 保持应用在后台即可收到提醒';

  @override
  String get reminderAndroidInstructions => '如果通知无法正常工作，请检查：\n• 已允许应用发送通知\n• 关闭应用的电池优化/省电模式\n• 允许应用在后台运行和自启动\n• Android 12+需要精确闹钟权限\n\n📱 小米手机特殊设置：\n• 设置 > 应用管理 > 蜜蜂记账 > 通知管理\n• 点击\"记账提醒\"渠道\n• 设置重要性为\"紧急\"或\"高\"\n• 开启\"横幅通知\"、\"声音\"、\"震动\"\n• 安全中心 > 应用管理 > 权限 > 自启动\n\n🔒 锁定后台方法：\n• 最近任务中找到蜜蜂记账\n• 向下拉动应用卡片显示锁定图标\n• 点击锁定图标防止被清理';

  @override
  String get categoryDetailLoadFailed => '加载失败';

  @override
  String get categoryDetailSummaryTitle => '分类汇总';

  @override
  String get categoryDetailTotalCount => '总笔数';

  @override
  String get categoryDetailTotalAmount => '总金额';

  @override
  String get categoryDetailAverageAmount => '平均金额';

  @override
  String get categoryDetailSortTitle => '排序';

  @override
  String get categoryDetailSortTimeDesc => '时间↓';

  @override
  String get categoryDetailSortTimeAsc => '时间↑';

  @override
  String get categoryDetailSortAmountDesc => '金额↓';

  @override
  String get categoryDetailSortAmountAsc => '金额↑';

  @override
  String get categoryDetailNoTransactions => '暂无交易记录';

  @override
  String get categoryDetailNoTransactionsSubtext => '该分类下还没有任何交易记录';

  @override
  String get categoryDetailDeleteFailed => '删除失败';

  @override
  String get categoryMigrationConfirmTitle => '确认迁移';

  @override
  String categoryMigrationConfirmMessage(Object count, Object fromName, Object toName) {
    return '确定要将「$fromName」的 $count 笔交易迁移到「$toName」吗？\n\n此操作不可撤销！';
  }

  @override
  String get categoryMigrationConfirmOk => '确认迁移';

  @override
  String get categoryMigrationCompleteTitle => '迁移完成';

  @override
  String categoryMigrationCompleteMessage(Object count, Object fromName, Object toName) {
    return '成功将 $count 笔交易从「$fromName」迁移到「$toName」。';
  }

  @override
  String get categoryMigrationFailedTitle => '迁移失败';

  @override
  String categoryMigrationFailedMessage(Object error) {
    return '迁移过程中发生错误：$error';
  }

  @override
  String categoryMigrationTransactionLabel(int count) {
    return '$count笔';
  }

  @override
  String get mineImportCompleteAllSuccess => '全部成功';

  @override
  String get mineCheckUpdateDetecting => '检测更新中...';

  @override
  String get mineCheckUpdateSubtitleDetecting => '正在检查最新版本';

  @override
  String get mineUpdateDownloadTitle => '下载更新';

  @override
  String get cloudTest => '测试';

  @override
  String get cloudSwitched => '已切换';

  @override
  String get cloudSwitchFailed => '切换失败';

  @override
  String get cloudSupabaseUrlLabel => 'Supabase URL';

  @override
  String get cloudSupabaseUrlHint => 'https://xxx.supabase.co';

  @override
  String get cloudAnonKeyLabel => 'Anon Key';

  @override
  String get cloudSelectServiceType => '选择云服务类型';

  @override
  String get cloudMultiDeviceWarningTitle => '多设备使用提醒';

  @override
  String get cloudMultiDeviceWarningMessage => '换设备前记得先上传，到新设备后先下载再记账。不要同时在两台设备上记同一个账本。点击查看详情 →';

  @override
  String get cloudWebdavUrlLabel => 'WebDAV 服务器地址';

  @override
  String get cloudWebdavUrlHint => 'https://dav.jianguoyun.com/dav/';

  @override
  String get cloudWebdavUsernameLabel => '用户名';

  @override
  String get cloudWebdavPasswordLabel => '密码';

  @override
  String get cloudWebdavPathHint => '/BeeCount';

  @override
  String get cloudS3EndpointLabel => '端点地址';

  @override
  String get cloudS3EndpointHint => 's3.amazonaws.com 或自定义端点';

  @override
  String get cloudS3RegionLabel => '区域';

  @override
  String get cloudS3RegionHint => 'us-east-1（留空自动）';

  @override
  String get cloudS3AccessKeyLabel => 'Access Key';

  @override
  String get cloudS3AccessKeyHint => '您的 Access Key ID';

  @override
  String get cloudS3SecretKeyLabel => 'Secret Key';

  @override
  String get cloudS3SecretKeyHint => '您的 Secret Access Key';

  @override
  String get cloudS3BucketLabel => '存储桶名称';

  @override
  String get cloudS3BucketHint => 'beecount-data';

  @override
  String get cloudS3UseSSLLabel => '使用 HTTPS';

  @override
  String get cloudS3PortLabel => '端口（可选）';

  @override
  String get cloudS3PortHint => '留空使用默认端口';

  @override
  String get cloudSupabaseBucketLabel => 'Storage Bucket 名称';

  @override
  String get cloudSupabaseBucketHint => '留空使用默认值 beecount-backups';

  @override
  String get authRememberAccount => '记住账号密码';

  @override
  String get authRememberAccountHint => '下次登录时自动填充（仅Supabase）';

  @override
  String get cloudConfigSaved => '配置已保存';

  @override
  String get cloudTestSuccess => '连接测试成功！';

  @override
  String get cloudTestFailed => '连接测试失败，请检查配置是否正确。';

  @override
  String get cloudTestError => '测试失败';

  @override
  String get authLogin => '登录';

  @override
  String get authEmail => '邮箱';

  @override
  String get authPassword => '密码';

  @override
  String get authInvalidEmail => '请输入有效的邮箱地址';

  @override
  String get authNoAccountYet => '还没有账号？';

  @override
  String get authViewRegisterGuide => '查看注册指引';

  @override
  String get authErrorInvalidCredentials => '邮箱或密码不正确。';

  @override
  String get authErrorEmailNotConfirmed => '邮箱未验证，请先到邮箱完成验证再登录。';

  @override
  String get authErrorRateLimit => '操作过于频繁，请稍后再试。';

  @override
  String get authErrorNetworkIssue => '网络异常，请检查网络后重试。';

  @override
  String get authErrorLoginFailed => '登录失败，请稍后再试。';

  @override
  String get authErrorEmailInvalid => '邮箱地址无效，请检查是否拼写有误。';

  @override
  String get authErrorWeakPassword => '密码过于简单，请包含字母和数字，长度至少 6 位。';

  @override
  String get importSelectCsvFile => '请选择文件进行导入（支持 CSV/TSV/XLSX 格式）';

  @override
  String get exportTitle => '导出';

  @override
  String get exportDescription => '将所选账本的账单导出为 CSV。';

  @override
  String get exportDateRange => '时间范围';

  @override
  String get exportAllDates => '全部时间';

  @override
  String get exportThisMonth => '本月';

  @override
  String get exportLastMonth => '上月';

  @override
  String get exportCustomDates => '自定义';

  @override
  String get exportCustomDateRangeTitle => '自定义时间范围';

  @override
  String get exportCountingTransactions => '正在统计账单…';

  @override
  String get exportRetryCount => '重试';

  @override
  String get exportCountFailed => '无法统计账单笔数。';

  @override
  String get exportEmptyRange => '该时间范围内没有账单，CSV 将保留表头。';

  @override
  String exportCountedButton(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '导出 $countString 笔';
  }

  @override
  String exportCountedShareButton(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '导出并分享 $countString 笔';
  }

  @override
  String get exportButtonIOS => '导出并分享';

  @override
  String get exportButtonAndroid => '导出数据';

  @override
  String exportSavedTo(String path) {
    return '已保存到：$path';
  }

  @override
  String get exportCsvHeaderType => '类型';

  @override
  String get exportCsvHeaderCategory => '分类';

  @override
  String get exportCsvHeaderSubCategory => '二级分类';

  @override
  String get exportCsvHeaderAmount => '金额';

  @override
  String get exportCsvHeaderAccount => '账户';

  @override
  String get exportCsvHeaderFromAccount => '转出账户';

  @override
  String get exportCsvHeaderToAccount => '转入账户';

  @override
  String get exportCsvHeaderNote => '备注';

  @override
  String get exportCsvHeaderTime => '时间';

  @override
  String get exportCsvHeaderTags => '标签';

  @override
  String get exportCsvHeaderAttachments => '附件';

  @override
  String get exportShareText => 'BeeCount 导出文件';

  @override
  String get exportSuccessTitle => '导出成功';

  @override
  String exportSuccessMessageIOS(String path) {
    return '已保存并可在分享历史中找到：\n$path';
  }

  @override
  String exportSuccessMessageAndroid(String path) {
    return '已保存到：\n$path';
  }

  @override
  String get exportFailedTitle => '导出失败';

  @override
  String get exportTypeIncome => '收入';

  @override
  String get exportTypeExpense => '支出';

  @override
  String get exportTypeTransfer => '转账';

  @override
  String get personalizeThemeHoney => '蜜蜂黄';

  @override
  String get personalizeThemeOrange => '火焰橙';

  @override
  String get personalizeThemeGreen => '琉璃绿';

  @override
  String get personalizeThemePurple => '青莲紫';

  @override
  String get personalizeThemePink => '樱绯红';

  @override
  String get personalizeThemeBlue => '晴空蓝';

  @override
  String get personalizeThemeMint => '林间月';

  @override
  String get personalizeThemeSand => '黄昏沙丘';

  @override
  String get personalizeThemeLavender => '雪与松';

  @override
  String get personalizeThemeSky => '迷雾仙境';

  @override
  String get personalizeThemeWarmOrange => '暖阳橘';

  @override
  String get personalizeThemeMintGreen => '薄荷青';

  @override
  String get personalizeThemeRoseGold => '玫瑰金';

  @override
  String get personalizeThemeDeepBlue => '深海蓝';

  @override
  String get personalizeThemeMapleRed => '枫叶红';

  @override
  String get personalizeThemeEmerald => '翡翠绿';

  @override
  String get personalizeThemeLavenderPurple => '薰衣草';

  @override
  String get personalizeThemeAmber => '琥珀黄';

  @override
  String get personalizeThemeRouge => '胭脂红';

  @override
  String get personalizeThemeIndigo => '靛青蓝';

  @override
  String get personalizeThemeOlive => '橄榄绿';

  @override
  String get personalizeThemeCoral => '珊瑚粉';

  @override
  String get personalizeThemeDarkGreen => '墨绿色';

  @override
  String get personalizeThemeViolet => '紫罗兰';

  @override
  String get personalizeThemeSunset => '日落橙';

  @override
  String get personalizeThemePeacock => '孔雀蓝';

  @override
  String get personalizeThemeLime => '柠檬绿';

  @override
  String get analyticsMonthlyAvg => '月均';

  @override
  String get analyticsDailyAvg => '日均';

  @override
  String get analyticsOverallAvg => '平均值';

  @override
  String get analyticsTotalIncome => '总收入： ';

  @override
  String get analyticsTotalExpense => '总支出： ';

  @override
  String get analyticsBalance => '结余： ';

  @override
  String analyticsAvgIncome(String avgLabel) {
    return '$avgLabel收入： ';
  }

  @override
  String analyticsAvgExpense(String avgLabel) {
    return '$avgLabel支出： ';
  }

  @override
  String get analyticsExpense => '支出';

  @override
  String get analyticsIncome => '收入';

  @override
  String analyticsTotal(String type) {
    return '总$type： ';
  }

  @override
  String analyticsAverage(String avgLabel) {
    return '$avgLabel： ';
  }

  @override
  String get updateCheckTitle => '检查更新';

  @override
  String updateNewVersionTitle(String version) {
    return '发现新版本 $version';
  }

  @override
  String get updateNoApkFound => '未找到APK下载链接';

  @override
  String get updateAlreadyLatest => '当前已是最新版本';

  @override
  String get updateCheckFailed => '检查更新失败';

  @override
  String get updatePermissionDenied => '权限被拒绝';

  @override
  String get updateUserCancelled => '用户取消';

  @override
  String get updateDownloadTitle => '下载更新';

  @override
  String updateDownloading(String percent) {
    return '下载中: $percent%';
  }

  @override
  String get updateDownloadBackgroundHint => '可以将应用切换到后台，下载会继续进行';

  @override
  String get updateCancelButton => '取消';

  @override
  String get updateBackgroundDownload => '后台下载';

  @override
  String get updateLaterButton => '稍后';

  @override
  String get updateDownloadButton => '下载';

  @override
  String get updateInstallingCachedApk => '正在安装缓存的APK';

  @override
  String get updateDownloadComplete => '下载完成';

  @override
  String get updateInstallStarted => '下载完成，安装程序已启动';

  @override
  String get updateInstallFailed => '安装失败';

  @override
  String get updateDownloadFailed => '下载失败';

  @override
  String get updateInstallNow => '立即安装';

  @override
  String get updateNotificationPermissionTitle => '通知权限被拒绝';

  @override
  String get updateCheckFailedTitle => '检测更新失败';

  @override
  String get updateDownloadFailedTitle => '下载失败';

  @override
  String get updateGoToGitHub => '前往GitHub';

  @override
  String get updateCannotOpenLink => '无法打开链接';

  @override
  String get updateNoLocalApkTitle => '未找到更新包';

  @override
  String get updateInstallPackageTitle => '安装更新包';

  @override
  String get updateMultiplePackagesTitle => '找到多个更新包';

  @override
  String get updateSearchFailedTitle => '查找失败';

  @override
  String get updateFoundCachedPackageTitle => '发现已下载的更新包';

  @override
  String get updateIgnoreButton => '忽略';

  @override
  String get updateInstallFailedTitle => '安装失败';

  @override
  String get updateInstallFailedMessage => '无法启动APK安装程序，请检查文件权限。';

  @override
  String get updateErrorTitle => '错误';

  @override
  String get updateCheckingPermissions => '检查权限...';

  @override
  String get updateCheckingCache => '检查本地缓存...';

  @override
  String get updatePreparingDownload => '准备下载...';

  @override
  String get updateUserCancelledDownload => '用户取消下载';

  @override
  String get updateStartingInstaller => '正在启动安装...';

  @override
  String get updateInstallerStarted => '安装程序已启动';

  @override
  String get updateInstallationFailed => '安装失败';

  @override
  String get updateDownloadCompleted => '下载完成';

  @override
  String get updateDownloadCompletedManual => '下载完成，可以手动安装';

  @override
  String get updateDownloadCompletedDialog => '下载完成，请手动安装（弹窗异常）';

  @override
  String get updateDownloadCompletedContext => '下载完成，请手动安装';

  @override
  String get updateDownloadFailedGeneric => '下载失败';

  @override
  String get updateCheckingUpdate => '正在检查更新...';

  @override
  String get updateCurrentLatestVersion => '当前已是最新版本';

  @override
  String get updateCheckFailedGeneric => '检查更新失败';

  @override
  String updateDownloadProgress(String percent) {
    return '下载中: $percent%';
  }

  @override
  String updateCheckingUpdateError(String error) {
    return '检查更新失败: $error';
  }

  @override
  String get updateNoLocalApkFoundMessage => '没有找到已下载的更新包文件。\n\n请先通过\"检查更新\"下载新版本。';

  @override
  String updateInstallPackageFoundMessage(String fileName, String fileSize, String time) {
    return '找到更新包：\n\n文件名：$fileName\n大小：${fileSize}MB\n下载时间：$time\n\n是否立即安装？';
  }

  @override
  String updateMultiplePackagesFoundMessage(int count, String path) {
    return '找到 $count 个更新包文件。\n\n建议使用最新下载的版本，或手动到文件管理器中安装。\n\n文件位置：$path';
  }

  @override
  String updateSearchLocalApkError(String error) {
    return '查找本地更新包时发生错误：$error';
  }

  @override
  String updateCachedPackageFoundMessage(String fileName, String fileSize) {
    return '检测到之前下载的更新包：\n\n文件名：$fileName\n大小：${fileSize}MB\n\n是否立即安装？';
  }

  @override
  String updateReadCachedPackageError(String error) {
    return '读取缓存更新包失败：$error';
  }

  @override
  String get updateOk => '知道了';

  @override
  String get updateCannotOpenLinkTitle => '无法打开链接';

  @override
  String get updateCachedVersionTitle => '发现已下载版本';

  @override
  String get updateCachedVersionMessage => '已找到之前下载的安装包...点击\\\"确定\\\"立即安装，点击\\\"取消\\\"关闭...';

  @override
  String get updateConfirmDownload => '立即下载并安装';

  @override
  String get updateDownloadCompleteTitle => '下载完成';

  @override
  String get updateInstallConfirmMessage => '新版本已下载完成，是否立即安装？';

  @override
  String get updateMirrorSelectTitle => '选择下载加速器';

  @override
  String get updateMirrorSelectHint => '如果下载缓慢，可以选择一个加速镜像。点击「测速」检测各镜像延迟。';

  @override
  String get updateMirrorTestButton => '测速';

  @override
  String updateMirrorTesting(int completed, int total) {
    return '正在测试 $completed/$total...';
  }

  @override
  String get updateMirrorDirectHint => '适合网络通畅的用户';

  @override
  String updateDownloadMirror(String mirror) {
    return '下载源: $mirror';
  }

  @override
  String get updateMirrorSettingTitle => '下载加速器';

  @override
  String get updateNotificationPermissionGuideText => '下载进度通知被关闭，但不影响下载功能。如需查看进度：';

  @override
  String get updateNotificationGuideStep1 => '进入系统设置 > 应用管理';

  @override
  String get updateNotificationGuideStep2 => '找到\\\"蜜蜂记账\\\"应用';

  @override
  String get updateNotificationGuideStep3 => '开启通知权限';

  @override
  String get updateNotificationGuideInfo => '即使不开启通知，下载也会在后台正常进行';

  @override
  String get currencyCNY => '人民币';

  @override
  String get currencyUSD => '美元';

  @override
  String get currencyEUR => '欧元';

  @override
  String get currencyJPY => '日元';

  @override
  String get currencyHKD => '港币';

  @override
  String get currencyTWD => '新台币';

  @override
  String get currencyGBP => '英镑';

  @override
  String get currencyAUD => '澳元';

  @override
  String get currencyCAD => '加元';

  @override
  String get currencyKRW => '韩元';

  @override
  String get currencySGD => '新加坡元';

  @override
  String get currencyMYR => '马来西亚林吉特';

  @override
  String get currencyTHB => '泰铢';

  @override
  String get currencyIDR => '印尼卢比';

  @override
  String get currencyPHP => '菲律宾比索';

  @override
  String get currencyVND => '越南盾';

  @override
  String get currencyINR => '印度卢比';

  @override
  String get currencyRUB => '俄罗斯卢布';

  @override
  String get currencyBYN => '白俄罗斯卢布';

  @override
  String get currencyNZD => '新西兰元';

  @override
  String get currencyCHF => '瑞士法郎';

  @override
  String get currencySEK => '瑞典克朗';

  @override
  String get currencyNOK => '挪威克朗';

  @override
  String get currencyDKK => '丹麦克朗';

  @override
  String get currencyBRL => '巴西雷亚尔';

  @override
  String get currencyMXN => '墨西哥比索';

  @override
  String get currencyTRY => '土耳其里拉';

  @override
  String get currencyZAR => '南非兰特';

  @override
  String get currencyAED => '阿联酋迪拉姆';

  @override
  String get currencySAR => '沙特里亚尔';

  @override
  String get currencyPLN => '波兰兹罗提';

  @override
  String get currencyCZK => '捷克克朗';

  @override
  String get currencyHUF => '匈牙利福林';

  @override
  String get currencyARS => '阿根廷比索';

  @override
  String get currencyCLP => '智利比索';

  @override
  String get currencyCOP => '哥伦比亚比索';

  @override
  String get currencyPEN => '秘鲁索尔';

  @override
  String get currencyEGP => '埃及镑';

  @override
  String get currencyNGN => '尼日利亚奈拉';

  @override
  String get currencyKZT => '哈萨克斯坦坚戈';

  @override
  String get currencyUAH => '乌克兰格里夫纳';

  @override
  String get currencyILS => '以色列新谢克尔';

  @override
  String get currencyPKR => '巴基斯坦卢比';

  @override
  String get currencyBDT => '孟加拉塔卡';

  @override
  String get currencyLKR => '斯里兰卡卢比';

  @override
  String get currencyMMK => '缅甸元';

  @override
  String get webdavConfiguredTitle => 'WebDAV 云服务已配置';

  @override
  String get webdavConfiguredMessage => 'WebDAV 云服务使用配置时提供的凭据，无需额外登录。';

  @override
  String get recurringTransactionTitle => '周期账单';

  @override
  String get recurringTransactionAdd => '添加周期账单';

  @override
  String get recurringTransactionEdit => '编辑周期账单';

  @override
  String get recurringTransactionFrequency => '周期频率';

  @override
  String get recurringTransactionDaily => '每天';

  @override
  String get recurringTransactionWeekly => '每周';

  @override
  String get recurringTransactionMonthly => '每月';

  @override
  String get recurringTransactionYearly => '每年';

  @override
  String get recurringTransactionInterval => '间隔';

  @override
  String get recurringTransactionDayOfMonth => '每月第几天';

  @override
  String get recurringTransactionStartDate => '开始日期';

  @override
  String get recurringTransactionEndDate => '结束日期';

  @override
  String get recurringTransactionNoEndDate => '永久周期';

  @override
  String get recurringTransactionDeleteConfirm => '确定要删除这个周期账单吗？';

  @override
  String get recurringTransactionEmpty => '暂无周期账单';

  @override
  String get recurringTransactionEmptyHint => '点击右上角 + 按钮添加';

  @override
  String recurringTransactionEveryNDays(int n) {
    return '每 $n 天';
  }

  @override
  String recurringTransactionEveryNWeeks(int n) {
    return '每 $n 周';
  }

  @override
  String recurringTransactionEveryNMonths(int n) {
    return '每 $n 个月';
  }

  @override
  String recurringTransactionEveryNYears(int n) {
    return '每 $n 年';
  }

  @override
  String get recurringTransactionUsageTitle => '使用说明';

  @override
  String get recurringTransactionUsageContent => '打开或切回 App、保存规则时会自动检查并补齐到期账单。点击卡片可编辑规则并查看接下来 3 次记账日期。';

  @override
  String get ledgerSelectTitle => '选择账本';

  @override
  String get ledgerSelect => '选择账本';

  @override
  String get syncNotConfiguredMessage => '未配置云端';

  @override
  String get syncNotLoggedInMessage => '未登录';

  @override
  String get syncCloudBackupCorruptedMessage => '云端备份内容无法解析，可能是早期版本编码问题造成的损坏。请点击\\\"上传当前账本到云端\\\"覆盖修复。';

  @override
  String get syncNoCloudBackupMessage => '云端暂无备份';

  @override
  String get syncAccessDeniedMessage => '403 拒绝访问（检查 storage RLS 策略与路径）';

  @override
  String get cloudTestConnection => '测试连接';

  @override
  String get cloudLocalStorageTitle => '本地存储';

  @override
  String get cloudLocalStorageSubtitle => '数据仅保存在本地设备';

  @override
  String get cloudCustomSupabaseTitle => '自定义 Supabase';

  @override
  String get cloudCustomSupabaseSubtitle => '点击配置自建Supabase服务';

  @override
  String get cloudCustomWebdavTitle => '自定义 WebDAV';

  @override
  String get cloudCustomWebdavSubtitle => '点击配置坚果云/Nextcloud等';

  @override
  String get cloudCustomS3Title => 'S3 协议存储';

  @override
  String get cloudCustomS3Subtitle => 'AWS S3 / Cloudflare R2 / MinIO';

  @override
  String get cloudBeeCountCloudTitle => 'BeeCount Cloud';

  @override
  String get cloudBeeCountCloudSubtitle => '自建云服务 · 增量同步 · 多设备协同';

  @override
  String get cloudConfigureBeeCountCloudTitle => '配置 BeeCount Cloud';

  @override
  String get cloudBeeCountCloudUrlLabel => '服务器地址';

  @override
  String get cloudBeeCountCloudUrlHint => 'https://your-server.com';

  @override
  String get cloudBeeCountCloudApiPrefixLabel => 'API 前缀';

  @override
  String get cloudBeeCountCloudApiPrefixHint => '/api/v1';

  @override
  String get cloudBeeCountCloudEmailLabel => '邮箱';

  @override
  String get cloudBeeCountCloudEmailHint => 'your@email.com';

  @override
  String get cloudBeeCountCloudPasswordLabel => '密码';

  @override
  String get cloudBeeCountCloudPasswordHint => '输入密码';

  @override
  String get syncLedgerDeletedRemotely => '云端账本已删除，已保留本地数据并暂停上传此账本。';

  @override
  String get cloudBeeCountCloudConnect => '登录并启用';

  @override
  String get cloudBeeCountCloudVerifying => '正在验证…';

  @override
  String get cloudBeeCountCloudInvalidUrl => '请输入包含 http:// 或 https:// 的服务器地址。';

  @override
  String get cloudBeeCountCloudLoginSuccess => '登录成功';

  @override
  String get cloudBeeCountCloudLoginFailed => '登录失败';

  @override
  String get cloudBeeCountCloudSyncSubtitle => '增量同步 · 多设备协同';

  @override
  String get cloudBeeCountCloudConnected => '已连接';

  @override
  String get cloudBeeCountCloudNotConnected => '未连接';

  @override
  String get cloudBeeCountCloudNotConnectedHint => '请先在云服务设置中配置并登录';

  @override
  String get cloudBeeCountCloudAutoSync => '增量同步';

  @override
  String get cloudBeeCountCloudAutoSyncHint => '数据变更自动同步到云端，无需手动操作';

  @override
  String get cloudBeeCountCloudMultiDevice => '多设备协同';

  @override
  String get cloudBeeCountCloudMultiDeviceHint => '多台设备间自动保持数据一致';

  @override
  String get cloudBeeCountCloudAttachment => '附件同步';

  @override
  String get cloudBeeCountCloudAttachmentHint => '账单图片等附件自动云端备份';

  @override
  String get cloudTabOffline => '离线模式';

  @override
  String get cloudTabBackup => '备份同步';

  @override
  String get cloudTabCloudSync => '云端协同';

  @override
  String get cloudIcloudSubtitle => '使用 Apple ID 自动同步';

  @override
  String get cloudIcloudNotAvailableTitle => 'iCloud 不可用';

  @override
  String get cloudIcloudNotAvailableMessage => '请在系统设置中登录 iCloud 账户后再试';

  @override
  String get cloudIcloudHelpTitle => 'iCloud 使用说明';

  @override
  String get cloudIcloudHelpPrerequisites => '前提条件';

  @override
  String get cloudIcloudHelpPrereq1 => '1. 设备已登录 Apple ID';

  @override
  String get cloudIcloudHelpPrereq2 => '2. 已开启 iCloud Drive';

  @override
  String get cloudIcloudHelpPrereq3 => '3. 设备已联网';

  @override
  String get cloudIcloudHelpCheckTitle => '如何检查 iCloud Drive';

  @override
  String get cloudIcloudHelpCheck1 => '1. 打开「设置」';

  @override
  String get cloudIcloudHelpCheck2 => '2. 点击顶部的 Apple ID';

  @override
  String get cloudIcloudHelpCheck3 => '3. 点击「iCloud」';

  @override
  String get cloudIcloudHelpCheck4 => '4. 确保「iCloud 云盘」已开启';

  @override
  String get cloudIcloudHelpFaqTitle => '常见问题';

  @override
  String get cloudIcloudHelpFaq1 => '如果提示不可用，请检查 iCloud Drive 是否开启';

  @override
  String get cloudIcloudHelpFaq2 => '首次使用可能需要等待几秒钟初始化';

  @override
  String get cloudIcloudHelpFaq3 => '数据存储在您的私人 iCloud 空间中';

  @override
  String get cloudIcloudHelpFaq4 => '同一 Apple ID 的设备可自动同步';

  @override
  String get cloudIcloudHelpNote => 'iCloud 同步使用您的 Apple ID，无需额外配置';

  @override
  String get cloudSupabaseHelpTitle => 'Supabase 配置说明';

  @override
  String get cloudSupabaseHelpIntro => '什么是 Supabase';

  @override
  String get cloudSupabaseHelpIntro1 => 'Supabase 是一个开源的后端即服务平台';

  @override
  String get cloudSupabaseHelpIntro2 => '提供免费套餐，足够个人使用';

  @override
  String get cloudSupabaseHelpIntro3 => '数据完全由您掌控';

  @override
  String get cloudSupabaseHelpSteps => '配置步骤';

  @override
  String get cloudSupabaseHelpStep1 => '1. 访问 supabase.com 注册账号';

  @override
  String get cloudSupabaseHelpStep2 => '2. 创建新项目（选择免费套餐）';

  @override
  String get cloudSupabaseHelpStep3 => '3. 进入项目设置 > API';

  @override
  String get cloudSupabaseHelpStep4 => '4. 复制 Project URL 和 anon key';

  @override
  String get cloudSupabaseHelpStep5 => '5. 粘贴到应用的配置中';

  @override
  String get cloudSupabaseHelpFaq => '常见问题';

  @override
  String get cloudSupabaseHelpFaq1 => '免费套餐有 500MB 存储空间';

  @override
  String get cloudSupabaseHelpFaq2 => '数据加密存储，安全可靠';

  @override
  String get cloudSupabaseHelpFaq3 => '支持多设备同步';

  @override
  String get cloudSupabaseHelpNote => '配置完成后需要注册/登录账号才能使用同步功能';

  @override
  String get cloudDetailedTutorial => '详细教程';

  @override
  String get cloudWebdavHelpTitle => 'WebDAV 配置说明';

  @override
  String get cloudWebdavHelpIntro => '什么是 WebDAV';

  @override
  String get cloudWebdavHelpIntro1 => 'WebDAV 是一种网络文件协议';

  @override
  String get cloudWebdavHelpIntro2 => '支持多种云盘和NAS设备';

  @override
  String get cloudWebdavHelpIntro3 => '数据存储在您自己的服务器上';

  @override
  String get cloudWebdavHelpProviders => '支持的服务商';

  @override
  String get cloudWebdavHelpProvider1 => '• 坚果云（推荐国内用户）';

  @override
  String get cloudWebdavHelpProvider2 => '• Nextcloud / ownCloud';

  @override
  String get cloudWebdavHelpProvider3 => '• 群晖 / 威联通 NAS';

  @override
  String get cloudWebdavHelpProvider4 => '• 其他支持 WebDAV 的服务';

  @override
  String get cloudWebdavHelpSteps => '配置步骤（以坚果云为例）';

  @override
  String get cloudWebdavHelpStep1 => '1. 登录坚果云网页版';

  @override
  String get cloudWebdavHelpStep2 => '2. 点击右上角账户名 > 账户信息';

  @override
  String get cloudWebdavHelpStep3 => '3. 选择「安全选项」标签';

  @override
  String get cloudWebdavHelpStep4 => '4. 添加应用密码（用于第三方应用）';

  @override
  String get cloudWebdavHelpStep5 => '5. 复制服务器地址、账号、应用密码';

  @override
  String get cloudWebdavHelpNote => '建议使用应用专用密码，而非账号密码';

  @override
  String get cloudS3HelpTitle => 'S3 存储配置说明';

  @override
  String get cloudS3HelpIntro => '什么是 S3';

  @override
  String get cloudS3HelpIntro1 => 'S3 是一种标准的对象存储协议';

  @override
  String get cloudS3HelpIntro2 => '支持多家云服务商';

  @override
  String get cloudS3HelpIntro3 => '数据存储在您选择的云服务中';

  @override
  String get cloudS3HelpProviders => '支持的服务商';

  @override
  String get cloudS3HelpProvider1 => '• AWS S3（Amazon Web Services）';

  @override
  String get cloudS3HelpProvider2 => '• Cloudflare R2（免费 10GB/月）';

  @override
  String get cloudS3HelpProvider3 => '• Backblaze B2（免费 10GB）';

  @override
  String get cloudS3HelpProvider4 => '• MinIO（自建服务）';

  @override
  String get cloudS3HelpProvider5 => '• 阿里云 OSS';

  @override
  String get cloudS3HelpProvider6 => '• 腾讯云 COS';

  @override
  String get cloudS3HelpProvider7 => '• 七牛云 Kodo';

  @override
  String get cloudS3HelpSteps => '配置步骤（以 Cloudflare R2 为例）';

  @override
  String get cloudS3HelpStep1 => '1. 登录 Cloudflare 控制台';

  @override
  String get cloudS3HelpStep2 => '2. 进入 R2 > 创建存储桶';

  @override
  String get cloudS3HelpStep3 => '3. 进入 R2 > 管理 R2 API 令牌';

  @override
  String get cloudS3HelpStep4 => '4. 创建 API 令牌并复制凭据';

  @override
  String get cloudS3HelpStep5 => '5. 粘贴端点、访问密钥、私密密钥和存储桶名称';

  @override
  String get cloudS3HelpNote => '推荐使用 Cloudflare R2，提供 10GB 免费存储且无流量费';

  @override
  String get cloudStatusNotTested => '未测试';

  @override
  String get cloudStatusNormal => '连接正常';

  @override
  String get cloudStatusFailed => '连接失败';

  @override
  String get cloudCannotOpenLink => '无法打开链接';

  @override
  String get cloudErrorAuthFailed => '认证失败: API Key 无效';

  @override
  String cloudErrorServerStatus(String code) {
    return '服务器返回状态码 $code';
  }

  @override
  String get cloudErrorWebdavNotSupported => '服务器不支持 WebDAV 协议';

  @override
  String get cloudErrorAuthFailedCredentials => '认证失败: 用户名或密码错误';

  @override
  String get cloudErrorAccessDenied => '访问被拒绝: 请检查权限';

  @override
  String cloudErrorPathNotFound(String path) {
    return '服务器路径不存在: $path';
  }

  @override
  String cloudErrorNetwork(String message) {
    return '网络错误: $message';
  }

  @override
  String get cloudTestSuccessTitle => '测试成功';

  @override
  String get cloudTestSuccessMessage => '连接正常,配置有效';

  @override
  String get cloudTestFailedTitle => '测试失败';

  @override
  String get cloudTestFailedMessage => '连接失败';

  @override
  String get cloudTestErrorTitle => '测试错误';

  @override
  String get cloudSwitchConfirmTitle => '切换云服务';

  @override
  String get cloudSwitchConfirmMessage => '切换云服务将登出当前账号,确认切换?';

  @override
  String get cloudSwitchFailedTitle => '切换失败';

  @override
  String get cloudSwitchFailedConfigMissing => '请先配置该云服务';

  @override
  String get cloudConfigInvalidTitle => '配置无效';

  @override
  String get cloudConfigInvalidMessage => '请填写完整信息';

  @override
  String get cloudSaveFailed => '保存失败';

  @override
  String cloudSwitchedTo(String type) {
    return '已切换到$type';
  }

  @override
  String get cloudConfigureSupabaseTitle => '配置 Supabase';

  @override
  String get cloudConfigureWebdavTitle => '配置 WebDAV';

  @override
  String get cloudConfigureS3Title => '配置 S3';

  @override
  String get cloudSupabaseAnonKeyHintLong => '粘贴完整的 anon key';

  @override
  String get cloudWebdavRemotePathHelp => '数据存储的远程目录路径';

  @override
  String get cloudWebdavRemotePathLabel => '远程路径';

  @override
  String get cloudWebdavRemotePathHelperText => '数据存储的远程目录路径';

  @override
  String get accountsTitle => '资产管理';

  @override
  String get accountsEmptyMessage => '还没有账户，点击右上角添加';

  @override
  String get accountAddTooltip => '添加账户';

  @override
  String get accountAddButton => '添加账户';

  @override
  String get accountBalance => '余额';

  @override
  String get accountUpdateBalance => '修改余额';

  @override
  String get accountBalanceAdjustmentTitle => '确认余额变更';

  @override
  String get accountBalanceAdjustmentChooseAction => '请选择这次余额变更的保存方式';

  @override
  String get accountBalanceAdjustmentOnly => '仅修改余额';

  @override
  String get accountBalanceAdjustmentOnlyMessage => '不创建交易；历史余额趋势会按新的余额基线重新计算。';

  @override
  String get accountBalanceAdjustmentCreate => '生成平账交易';

  @override
  String get accountBalanceAdjustmentCreateMessage => '同时新增一笔普通收入或支出，归入“平账”分类，并计入收支和预算统计。';

  @override
  String get accountBalanceAdjustmentConfirmOnly => '确认仅修改余额';

  @override
  String get accountBalanceAdjustmentConfirmCreate => '确认并生成平账交易';

  @override
  String get accountBalanceCurrent => '当前余额';

  @override
  String get accountBalanceAfterAdjustment => '调整后余额';

  @override
  String get accountBalanceDifference => '本次差额';

  @override
  String get accountBalanceUnchanged => '余额未发生变化';

  @override
  String get accountEditTitle => '编辑账户';

  @override
  String get accountNewTitle => '新建账户';

  @override
  String get accountNameLabel => '账户名称';

  @override
  String get accountNameHint => '例如：工商银行、支付宝等';

  @override
  String get accountNameRequired => '请输入账户名称';

  @override
  String get accountNameDuplicate => '账户名称已存在，请使用其他名称';

  @override
  String get accountTypeLabel => '账户类型';

  @override
  String get accountTypeCash => '现金';

  @override
  String get accountTypeBankCard => '银行卡';

  @override
  String get accountTypeCreditCard => '信用卡';

  @override
  String get accountTypeAlipay => '支付宝';

  @override
  String get accountTypeWechat => '微信';

  @override
  String get accountTypeOther => '其他';

  @override
  String get accountInitialBalance => '初始资金';

  @override
  String get accountInitialBalanceHint => '请输入初始资金（可选）';

  @override
  String get accountDeleteWarningTitle => '确认删除';

  @override
  String accountDeleteWarningMessage(int count) {
    return '该账户有 $count 笔关联交易，删除后交易记录中的账户信息将被清空。确认删除吗？';
  }

  @override
  String get accountDeleteReview => '处理关联交易';

  @override
  String get accountDeleteHint => '请为每笔交易选择其他同币种账户，或选择一并删除。';

  @override
  String accountDeletePending(int pending, int total) {
    return '待处理 $pending / $total';
  }

  @override
  String get accountDeleteBulkMove => '批量移动未处理项';

  @override
  String get accountDeleteBulkHint => '仅移动符合条件的交易，无法移动的仍需单独处理。';

  @override
  String get accountDeletePick => '选择处理方式';

  @override
  String get accountDeleteWith => '一并删除';

  @override
  String accountDeleteMove(String name) {
    return '移至 $name';
  }

  @override
  String get accountDeleteNoTarget => '没有可用的同币种账户，转账不能转入原账户。';

  @override
  String accountDeleteSummary(String name, int moves, int deletions) {
    return '删除「$name」并移动 $moves 笔、删除 $deletions 笔交易？此操作无法撤销。';
  }

  @override
  String accountDeleteRecurring(int count) {
    return '将停用 $count 个关联的本地周期模板，保留模板供重新设置。';
  }

  @override
  String get accountDeleteStale => '账户或交易已有变动，请重新核对。';

  @override
  String get accountDeleteReadOnly => '关联交易中有无法修改的共享账本交易，不能删除此账户。';

  @override
  String get accountDeletePayment => '请先撤销关联的退款、报销或还款，或在列表中将它们也标记为删除。';

  @override
  String get accountDeleteConfirm => '确认删除该账户吗？';

  @override
  String get accountSelectTitle => '选择账户';

  @override
  String get accountNone => '不选择账户';

  @override
  String get accountsEnableFeature => '启用账户功能';

  @override
  String get accountHide => '隐藏账户';

  @override
  String get accountUnhide => '恢复账户';

  @override
  String get accountRestore => '恢复';

  @override
  String get accountHiddenTag => '已隐藏';

  @override
  String get accountHiddenSection => '已隐藏';

  @override
  String accountHiddenSectionSummary(int count, String total) {
    return '已隐藏 $count · 合计 $total';
  }

  @override
  String get accountHideConfirmTitle => '隐藏此账户？';

  @override
  String get accountHideConfirmBody => '隐藏后无法再记账到它，新增记账时也不再显示；历史交易与余额保留，可随时恢复。';

  @override
  String accountHideRecurringWarn(int count) {
    return '有 $count 个周期账单在用此账户，隐藏后这些账单将跳过生成，建议先改到其他账户。';
  }

  @override
  String get accountHideClearedDefault => '已取消其默认账户设置';

  @override
  String get accountHiddenToast => '已隐藏';

  @override
  String get accountRestoredToast => '已恢复';

  @override
  String get privacyOpenSourceUrlError => '无法打开链接';

  @override
  String get updateCorruptedFileTitle => '安装包已损坏';

  @override
  String get updateCorruptedFileMessage => '检测到之前下载的安装包不完整或已损坏，是否删除并重新下载？';

  @override
  String get welcomeTitle => '欢迎使用 BeeCount';

  @override
  String get welcomeDescription => '一个真正尊重您隐私的记账应用';

  @override
  String get welcomeCurrencyDescription => '选择您常用的货币，之后可以随时在设置中更改';

  @override
  String get welcomeCreateDefaultLedger => '创建默认账本';

  @override
  String get welcomePrivacyTitle => '开源透明 · 社群驱动';

  @override
  String get welcomePrivacyFeature1 => '100% 开源代码，接受社区监督';

  @override
  String get welcomePrivacyFeature2 => '无隐私顾虑，数据完全本地存储';

  @override
  String get welcomeOpenSourceFeature1 => '活跃的开发者社群，持续改进';

  @override
  String get welcomeViewGitHub => '访问 GitHub 仓库';

  @override
  String get welcomeCloudSyncTitle => '可选的云同步';

  @override
  String get welcomeCloudSyncDescription => 'BeeCount 支持多种同步方式，数据完全由你掌控';

  @override
  String get welcomeCloudSyncFeature1 => '完全离线使用，无需云服务';

  @override
  String get welcomeCloudSyncFeature2 => 'BeeCount Cloud 自建云（多设备实时协同 + Web 端）';

  @override
  String get welcomeCloudSyncFeature3 => 'iCloud / WebDAV / Supabase / S3 任选';

  @override
  String get widgetManagement => '桌面小组件';

  @override
  String get widgetManagementDesc => '在主屏幕快速查看收支情况';

  @override
  String get widgetPreview => '小组件预览';

  @override
  String get widgetPreviewDesc => '小组件会自动显示当前账本的实际数据，主题色跟随应用设置';

  @override
  String get widgetGalleryTitle => '组件库';

  @override
  String get widgetGalleryDesc => '以下为示例效果，实际将显示当前账本的真实数据，主题色跟随 App 设置';

  @override
  String get widgetGalleryGlanceTitle => '收支速览';

  @override
  String get widgetGalleryGlanceDesc => '今日和本月收支一目了然';

  @override
  String get widgetGalleryNetWorthDesc => '总资产、总负债与净值趋势';

  @override
  String get widgetGalleryQuickAddTitle => '快速记账';

  @override
  String get widgetGalleryQuickAddDesc => '查看常用分类，轻点卡片记一笔支出。';

  @override
  String get widgetGalleryBudgetDesc => '预算进度实时掌握';

  @override
  String get widgetGalleryRecentDesc => '快速查看最近几笔账单';

  @override
  String get widgetGalleryDashboardTitle => '综合仪表盘';

  @override
  String get widgetDashboardTitle => '本月概览';

  @override
  String get widgetGalleryDashboardDesc => '收支、趋势与最近交易一屏看尽';

  @override
  String get widgetGalleryConsumptionRhythmDesc => '近 30 天消费节奏一眼看清';

  @override
  String get widgetGalleryBeeTrailDesc => '用蜂巢格养成每日记账习惯';

  @override
  String get widgetSizeSmall => '小号';

  @override
  String get widgetSizeMedium => '中号';

  @override
  String get widgetSizeLarge => '大号';

  @override
  String get howToAddWidget => '如何添加小组件';

  @override
  String get iosWidgetStep1 => '长按主屏幕空白区域，进入编辑模式';

  @override
  String get iosWidgetStep2 => '点击左上角的\"+\"按钮';

  @override
  String get iosWidgetStep3 => '搜索并选择\"蜜蜂记账\"';

  @override
  String get iosWidgetStep4 => '选择所需尺寸，将小组件添加到主屏幕';

  @override
  String get androidWidgetStep1 => '长按主屏幕空白区域';

  @override
  String get androidWidgetStep2 => '选择\"小组件\"或\"Widgets\"';

  @override
  String get androidWidgetStep3 => '找到并长按\"蜜蜂记账\"小组件';

  @override
  String get androidWidgetStep4 => '拖动到主屏幕合适位置';

  @override
  String get aboutWidget => '关于小组件';

  @override
  String get widgetDescription => '小组件显示最近一次更新的账本数据。语言和外观设为跟随系统时，可以在桌面直接切换。';

  @override
  String get widgetQuickEntryTitle => '快捷记账';

  @override
  String get widgetQuickEntryDesc => '轻点中号「收支速览」左侧记支出，右侧记收入。「快速记账」整张卡都可以点按。转账可通过快捷指令打开 beecount://new?type=transfer。';

  @override
  String get appName => '蜜蜂记账';

  @override
  String get monthSuffix => '月';

  @override
  String get todayExpense => '今日支出';

  @override
  String get todayIncome => '今日收入';

  @override
  String get monthExpense => '本月支出';

  @override
  String get monthIncome => '本月收入';

  @override
  String get autoScreenshotBilling => '截图自动记账';

  @override
  String get autoScreenshotBillingDesc => '截图后自动识别支付信息';

  @override
  String get autoScreenshotBillingTitle => '截图自动记账';

  @override
  String get featureDescription => '功能说明';

  @override
  String get featureDescriptionContent => '截图支付页面后，系统会自动识别金额和商家信息，并创建支出记录。\n\n⚡ 识别速度约 2-3 秒（部分设备可能更长）\n🤖 智能匹配分类\n📝 自动填写备注\n\n⚠️ 注意：\n• 不同设备截图入库速度不同，识别延迟可能 5-10 秒\n• 部分设备可能无法正常工作，取决于系统实现\n• 识别成功后会自动跳过已处理的截图\n• 受Android分区存储限制（Android 10+），应用无法删除系统截图，需手动清理相册';

  @override
  String get autoBilling => '自动记账';

  @override
  String get enabled => '已启用';

  @override
  String get disabled => '已禁用';

  @override
  String get photosPermissionRequired => '需要照片权限才能监听截图';

  @override
  String get enableSuccess => '自动记账已启用';

  @override
  String get disableSuccess => '自动记账已禁用';

  @override
  String get autoBillingBatteryTitle => '保持后台运行';

  @override
  String get autoBillingBatteryGuideTitle => '电池优化设置';

  @override
  String get autoBillingBatteryDesc => '自动记账需要应用在后台保持运行。部分手机会在锁屏后自动清理后台应用，导致自动记账功能失效。建议关闭电池优化以确保功能正常工作。';

  @override
  String get autoBillingCheckBattery => '检查电池优化状态';

  @override
  String get autoBillingBatteryWarning => '⚠️ 未关闭电池优化，应用可能会被系统自动清理，导致自动记账失效。建议点击上方\"去设置\"按钮关闭电池优化。';

  @override
  String get enableFailed => '启用失败';

  @override
  String get disableFailed => '禁用失败';

  @override
  String get iosAutoFeatureDesc => '通过iOS\"快捷指令\"应用，实现截图后自动识别支付信息并记账。设置后，每次截图都会自动触发识别。';

  @override
  String get iosAutoShortcutConfigTitle => '配置步骤：';

  @override
  String get iosAutoShortcutStep1 => '打开\"快捷指令\"应用，点击右上角\"+\"创建新快捷指令';

  @override
  String get iosAutoShortcutStep2 => '添加\"截屏\"操作';

  @override
  String get iosAutoShortcutStep3 => '搜索并添加\"蜜蜂记账 - 截图自动记账\"操作';

  @override
  String get iosAutoShortcutStep4 => '将\"蜜蜂记账\"的截图参数设置为上一步的\"截屏\"';

  @override
  String get iosAutoShortcutStep5 => '（可选）在系统设置 > 辅助功能 > 触控 > 轻点背面中，绑定此快捷指令';

  @override
  String get iosAutoShortcutStep6 => '完成！支付时双击手机背部即可快速记账';

  @override
  String get iosAutoShortcutRecommendedTip => '✅ 推荐：在\"轻点背面\"中绑定快捷指令后，支付时双击手机背部即可自动截图并识别记账，无需手动截图。';

  @override
  String get iosAutoBackTapTitle => '💡 双击背部快速触发（推荐）';

  @override
  String get iosAutoBackTapDesc => '设置 > 辅助功能 > 触控 > 轻点背面\n• 选择\"轻点两下\"或\"轻点三下\"\n• 选择刚创建的快捷指令\n• 完成后，支付时双击手机背面即可自动记账，无需截图';

  @override
  String get iosAutoTutorialTitle => '视频教程';

  @override
  String get iosAutoTutorialDesc => '查看详细配置视频教程';

  @override
  String get iosAutoImportTitle => '一键获取快捷指令';

  @override
  String get iosAutoImportDesc => '点击下方按钮，自动导入已配置好的「截屏 → 自动记账」快捷指令，无需手动添加“截屏”操作和连接参数。导入后建议在「轻点背面」中绑定它。';

  @override
  String get iosAutoImportButton => '获取快捷指令';

  @override
  String get iosAutoImportFailed => '无法打开快捷指令链接，请检查网络后重试';

  @override
  String get iosAutoManualConfigTitle => '手动配置（高级）';

  @override
  String get iosAutoManualConfigDesc => '若一键导入不可用，可按以下步骤手动创建快捷指令。';

  @override
  String get aiSettingsTitle => 'AI 服务设置';

  @override
  String get aiSettingsSubtitle => '配置 AI 服务商和能力绑定';

  @override
  String get aiEnableTitle => '启用AI小助手';

  @override
  String get aiEnableSubtitle => '使用 AI 视觉识别账单截图,提取金额、商家、时间等信息,并支持自然语言对话';

  @override
  String get aiEnableToastOn => 'AI小助手已启用';

  @override
  String get aiEnableToastOff => 'AI小助手已关闭';

  @override
  String get aiStrategyTitle => '执行策略';

  @override
  String get aiStrategyLocalFirst => '本地优先（推荐）';

  @override
  String get aiStrategyCloudFirst => '云端优先';

  @override
  String get aiStrategyCloudFirstDesc => '优先使用云端API，失败后降级到本地';

  @override
  String get aiStrategyLocalOnly => '仅本地';

  @override
  String get aiStrategyCloudOnly => '仅云端';

  @override
  String get aiStrategyCloudOnlyDesc => '只使用云端API，不下载模型';

  @override
  String get aiStrategyUnavailable => '本地模型训练中，敬请期待';

  @override
  String aiStrategySwitched(String strategy) {
    return '已切换: $strategy';
  }

  @override
  String get aiCloudApiKeyHint => '输入智谱AI的API Key';

  @override
  String get aiCloudApiKeyHintCustom => '输入API Key';

  @override
  String get aiCloudApiKeyHelper => 'GLM-*-Flash模型完全免费';

  @override
  String get aiCloudApiGetKey => '获取API Key';

  @override
  String get aiCloudApiTutorial => '详细教程';

  @override
  String get aiCloudApiTestKey => '测试连接';

  @override
  String get aiChatConfigWarning => '未配置 AI 服务商，请先在设置中添加并绑定';

  @override
  String get aiChatGoToSettings => '去设置';

  @override
  String get aiOcrRecognizing => '正在识别账单...';

  @override
  String get aiOcrNoAmount => '未识别到有效金额，请手动记账';

  @override
  String get aiNotConfiguredHint => '未配置 AI 服务，请前往「我的 → 智能记账 → AI 服务设置」配置';

  @override
  String get aiOcrCheckLog => '识别失败，请查看日志了解详情';

  @override
  String get aiOcrNoBill => '未识别到账单信息，请确认图片是账单后重试';

  @override
  String get aiNotConfiguredNotificationTitle => '❌ 无法识别截图';

  @override
  String get aiNotConfiguredNotificationBody => '未配置 AI 服务，点击前往设置';

  @override
  String get autoBillingNotifyDetectedTitle => '✅ 检测到截图';

  @override
  String get autoBillingNotifyWaitingFileBody => '正在等待文件写入...';

  @override
  String get autoBillingNotifyRecognizingScreenshotTitle => '正在识别截图...';

  @override
  String get autoBillingNotifyVisionAnalyzingBody => '正在调用 AI 视觉分析支付信息，请稍候';

  @override
  String get autoBillingNotifyRecognizingTextTitle => '⏳ 正在识别';

  @override
  String get autoBillingNotifyTextAnalyzingBody => '正在调用 AI 解析支付信息...';

  @override
  String get autoBillingNotifyRecognizeFailedTitle => '❌ 识别失败';

  @override
  String get autoBillingNotifyRecognizeFailedBody => '无法从截图提取账单信息，请检查 AI 配置或图片';

  @override
  String get autoBillingNotifyNoBillTitle => '未识别到账单';

  @override
  String get autoBillingNotifyNoBillBody => '这张截图未识别到账单信息，可能不是账单';

  @override
  String get autoBillingNotifyFileUnavailableTitle => '识别失败';

  @override
  String get autoBillingNotifyFileUnavailableBody => '截图文件不可用';

  @override
  String get autoBillingNotifyNoLedgerTitle => '❌ 自动记账失败';

  @override
  String get autoBillingNotifyNoLedgerBody => '无可用账本，请先创建账本';

  @override
  String get autoBillingNotifyNoAmountBody => '未能识别出金额信息';

  @override
  String get autoBillingNotifyCreateFailedTitle => '❌ 创建失败';

  @override
  String get autoBillingNotifyCreateFailedBody => '无法创建交易记录';

  @override
  String get autoBillingNotifyProcessFailedTitle => '❌ 处理失败';

  @override
  String autoBillingNotifyProcessFailedBody(String error) {
    return '错误：$error';
  }

  @override
  String autoBillingNotifySuccessSingleTitle(String amount) {
    return '✅ 自动记账成功 ¥$amount';
  }

  @override
  String autoBillingNotifySuccessMultiTitle(int count) {
    return '✅ 自动记账成功 $count 笔';
  }

  @override
  String autoBillingNotifySuccessMultiBody(String amount) {
    return '合计 ¥$amount';
  }

  @override
  String autoBillingNotifySuccessSingleBodyNote(String note) {
    return '备注：$note';
  }

  @override
  String get autoBookingUndone => '已撤销这笔自动记账';

  @override
  String get autoBookingUnlock => '请解锁后再撤销这笔账单';

  @override
  String get autoBillingNotifySuccessSingleBodyDefault => '已自动创建记录';

  @override
  String get aiOcrNoLedger => '未找到账本';

  @override
  String aiBillingRateMissingHint(String currency) {
    return '⚠️ 未取到 $currency 汇率，已按 1:1 暂记，可在统计页「补折算」修正';
  }

  @override
  String get aiPromptVarCurrencies => '账本主币种 + 已在用的外币账户';

  @override
  String get aiPromptVarBillGuard => '账单过滤段（仅截图 / 自动记账时注入）';

  @override
  String aiPromptMissingVarsHint(String vars) {
    return '你的自定义模板缺少这些变量，对应能力会失效：$vars';
  }

  @override
  String aiPromptInsertVarSection(String name) {
    return '插入 $name 段落';
  }

  @override
  String aiPromptVarSectionInserted(String name) {
    return '已追加 $name 段落，确认后保存';
  }

  @override
  String aiOcrSuccess(String type, String amount) {
    return '✅ $type账单创建成功 ¥$amount';
  }

  @override
  String aiOcrFailed(String error) {
    return '识别失败: $error';
  }

  @override
  String get aiOcrCreateFailed => '创建账单失败';

  @override
  String get aiTypeIncome => '收入';

  @override
  String get aiTypeExpense => '支出';

  @override
  String get cloudSyncPageTitle => '云同步';

  @override
  String get cloudSyncPageSubtitle => '手动上传和下载账本数据';

  @override
  String get cloudTutorialTitle => '使用教程';

  @override
  String get cloudTutorialIntro => 'BeeCount Cloud 是可以自建的云同步服务端,支持多设备实时协同。流程很简单:';

  @override
  String get cloudTutorialStep1Title => '第一步:部署或选择服务器';

  @override
  String get cloudTutorialStep1Desc => '自己部署:Docker 一行命令拉起(见 GitHub README 的 Docker 指南)。或直接使用朋友/团队已有的 BeeCount Cloud 服务器。';

  @override
  String get cloudTutorialStep2Title => '第二步:获取账号';

  @override
  String get cloudTutorialStep2Desc => 'BeeCount Cloud 不支持自助注册(避免公网服务被滥用)。自己部署的同学:首次启动 Docker 日志里会打印随机管理员账号密码,直接用。加入他人服务器的同学:让管理员在 Web 后台 →「用户」里帮你添加账号。';

  @override
  String get cloudTutorialStep3Title => '第三步:登录并开启同步';

  @override
  String get cloudTutorialStep3Desc => '在云服务中选择 BeeCount Cloud，填写服务器地址、邮箱和密码，点击「登录并启用」。如果开启了双重验证，请按提示完成验证。登录后会自动同步账本。';

  @override
  String get cloudTutorialStep4Title => '第四步:其他设备登录';

  @override
  String get cloudTutorialStep4Desc => '手机、平板、Web 三端用同一账号登录,数据即刻互通。修改几秒内互相感知。';

  @override
  String get cloudTutorialTipTitle => '小贴士';

  @override
  String get cloudTutorialTipDesc => 'Web 端地址 = 服务器地址,浏览器直接访问即可。登录后可以管理账本、成员、查看日志。';

  @override
  String get cloudTutorialFeaturesTitle => '特色功能';

  @override
  String get cloudTutorialFeature1 => '📱 多设备实时协同:手机 A + 手机 B + Web 三端同账号,数据秒级同步';

  @override
  String get cloudTutorialFeature2 => '🌐 自带 Web 管理端:一个 Docker 镜像包含 server + web,浏览器即可使用';

  @override
  String get cloudTutorialFeature3 => '👥 多用户独立:一个服务器可以多人注册,各自数据完全隔离';

  @override
  String get cloudTutorialFeature4 => '🤝 共享账本:邀请家人 / 团队一起记同一本,实时秒级同步';

  @override
  String get cloudTutorialGotIt => '我知道了';

  @override
  String get cloudSyncHint => '下载时可自动对比差异并逐条预览。非实时同步，请避免多设备同时编辑同一账本。同步范围为账本数据（含关联的账户、分类、标签），不含附件。';

  @override
  String get cloudSyncNow => '立即同步';

  @override
  String get cloudSyncNowHint => '推送本地变更并拉取远端更新';

  @override
  String get cloudSyncInProgress => '正在同步...';

  @override
  String cloudSyncComplete(int pushed, int pulled) {
    return '同步完成：推送 $pushed 条，拉取 $pulled 条';
  }

  @override
  String get cloudAutoSyncHint => '数据变更后自动同步到云端';

  @override
  String get dataManagement => '数据管理';

  @override
  String get dataManagementDesc => '导入导出、分类、标签与附件';

  @override
  String get dataManagementPageTitle => '数据管理';

  @override
  String get dataManagementPageSubtitle => '管理账单数据和分类';

  @override
  String get dataManagementAttachmentHint => '还原数据时，请先导入附件包，再导入账本数据（CSV或云同步），以确保附件正确关联。';

  @override
  String get smartBilling => '智能记账';

  @override
  String get smartBillingDesc => 'AI 识别、自动记账、周期与提醒';

  @override
  String get smartBillingPageTitle => '智能记账';

  @override
  String get smartBillingPageSubtitle => 'AI和自动化记账功能';

  @override
  String get smartBillingGuideHint => '长按首页底部的「＋」即可选择记账方式。';

  @override
  String get smartBillingImageBilling => '图片记账';

  @override
  String get smartBillingImageBillingDesc => '长按「记账」，从相册选择支付截图';

  @override
  String get smartBillingImageBillingGuide => '选择「相册」，选取支付截图。AI 会识别金额、商家和交易时间。';

  @override
  String get smartBillingVisionAIRequired => '请在「我的 → 智能记账 → AI 服务设置」配置图片理解服务。';

  @override
  String get smartBillingCameraBilling => '拍照记账';

  @override
  String get smartBillingCameraBillingDesc => '长按「记账」选择拍照，拍摄票据';

  @override
  String get smartBillingCameraBillingGuide => '选择「拍照」，对准票据拍摄。确保金额、商家和交易时间清晰可见，方便 AI 识别。';

  @override
  String get smartBillingVoiceBilling => '语音记账';

  @override
  String get smartBillingVoiceBillingDesc => '长按「记账」选择语音，说出金额和用途';

  @override
  String get smartBillingVoiceBillingGuide => '选择「语音」，说出金额和用途，例如「午餐花了 28 元」。AI 会将语音转成文字并提取账单信息。';

  @override
  String get smartBillingAIRequired => '请在「我的 → 智能记账 → AI 服务设置」配置语音转文字服务。';

  @override
  String get smartBillingAutoTags => '自动关联标签';

  @override
  String get smartBillingAutoTagsDesc => '智能记账时自动根据分类关联常用标签';

  @override
  String get smartBillingAutoAttachment => '图片记账添加附件';

  @override
  String get smartBillingAutoAttachmentDesc => '图片/拍照记账时自动将原图添加为附件';

  @override
  String get autoScreenshotBillingIosTitle => '快捷指令记账';

  @override
  String get autoScreenshotBillingIosDesc => '通过快捷指令自动识别支付信息记账';

  @override
  String get shareBilling => '分享记账';

  @override
  String get shareBillingDesc => '从支付宝/微信分享支付截图即可记账';

  @override
  String get shareBillingGuide => '在支付宝、微信、相册等应用中看到支付截图时，点击「分享」并选择「蜜蜂记账」，即可自动识别金额、商家、时间等信息并记账，无需先保存截图。';

  @override
  String get shareBillingActionHint => '分享后会在后台自动识别记账，无需手动打开蜜蜂记账';

  @override
  String get automation => '周期与提醒';

  @override
  String get automationDesc => '周期记账、记账提醒';

  @override
  String get automationPageTitle => '周期与提醒';

  @override
  String get automationPageSubtitle => '周期记账和提醒设置';

  @override
  String get appearanceSettings => '外观与主题';

  @override
  String get appearanceSettingsDesc => '主题色、显示缩放与深色模式';

  @override
  String get appearanceSettingsPageTitle => '外观与主题';

  @override
  String get appearanceSettingsPageSubtitle => '主题、配色和显示缩放';

  @override
  String get about => '关于';

  @override
  String get aboutDesc => '版本信息与日志';

  @override
  String get mineRateApp => '给应用评分';

  @override
  String get mineRateAppSubtitle => '在App Store上为我们打分';

  @override
  String get aboutPageTitle => '关于';

  @override
  String get aboutPageSubtitle => '自用修改版';

  @override
  String get aboutPageLoadingVersion => '加载版本号中...';

  @override
  String get aboutWebsite => '官方网站';

  @override
  String get aboutGitHubRepo => 'GitHub 仓库';

  @override
  String get aboutXiaohongshu => '小红书';

  @override
  String get aboutDouyin => '抖音';

  @override
  String get aboutTelegram => 'Telegram 群';

  @override
  String get aboutSupportDevelopment => '支持开发';

  @override
  String get aboutSupportDevelopmentSubtitle => '请开发者喝杯咖啡';

  @override
  String get aboutDeveloperStoryTitle => '开发者的话';

  @override
  String get aboutDeveloperStory => '从 2015 年实习起，我坚持记账至今已超过十年。因为担心记账软件的广告、付费、隐私泄露和停运跑路，我决定自己做一个——最初只是给自己和家人用的小工具。\n\n2025 年 9 月，蜜蜂记账发布了第一个版本。说实话，那时候心里没什么底，不知道会不会有人用。但慢慢地，开始收到用户的反馈——有人说终于找到了一款干净的记账软件，有人提了很好的建议，也有人默默给了五星好评。每一条反馈都让我觉得，这件事值得继续做下去。\n\n蜜蜂记账没有广告、没有会员、完全免费开源。你的每一笔数据都只存在你自己的手机里，不会被上传到任何第三方服务器。但上架和维护一款 App 并非零成本——开发者账号、服务器等开支目前靠社区捐赠勉强支撑，每一次适配新系统、修复 Bug、开发新功能，也都是工作之余一点点完成的。\n\n如果你觉得蜜蜂记账对你有帮助，一个好评、一次分享或一笔捐赠，都能让这个小项目走得更远。谢谢你的信任。';

  @override
  String get aboutRelatedProducts => '更多产品';

  @override
  String get aboutBeeAssets => '蜜蜂家当 BeeAssets';

  @override
  String get aboutBeeAssetsSubtitle => '可视化你的全部资产配置';

  @override
  String get aboutBeeAssetsIntro => '蜜蜂记账侧重日常流水,蜜蜂家当是它的开源姐妹产品,专注资产配置可视化:跨账户净资产趋势、房产 / 投资 / 加密资产分类、收益率与持仓时长、配置占比一目了然。完全开源免费,数据本地加密,不上传任何个人信息。';

  @override
  String get aboutBeeDNS => '蜜蜂域名 BeeDNS';

  @override
  String get aboutBeeDNSSubtitle => '简洁高效的 DNS 管理工具';

  @override
  String get aboutBeeDNSIntro => '如果你的域名分散在 Cloudflare 和阿里云,蜜蜂域名把它们聚合在一处管理:批量改记录、A/AAAA 切换、解析迁移、子域名批量管理 — 不用在两家控制台来回切。';

  @override
  String get aboutSunkept => '曦纪 Sunkept';

  @override
  String get aboutSunkeptSubtitle => '倒数日与纪念日';

  @override
  String get aboutSunkeptIntro => '用桌面小组件看倒数和纪念日。iPhone 支持灵动岛和锁屏实时活动。';

  @override
  String get aboutSunkeptAndroidBetaGuide => '1. 点「发送邮件」，附上 Google Play 登录邮箱。\n2. 获批后用同一账号在测试页点「成为测试人员」。\n3. 前往 Google Play 安装曦纪。';

  @override
  String get aboutSunkeptJoinAndroidBeta => '打开 Google Play 测试页';

  @override
  String get productPromoAndroidTitle => '申请加入内测';

  @override
  String get productPromoAndroidMessage => '这款 App 还在 Google Play 内测阶段,需要邀请才能下载。\n\n申请方式:发邮件给我们,告诉我们你的 Google 账号邮箱(必填),以及简单说明使用场景(可选)。我们会在 1-3 天内回复并加你到内测白名单。';

  @override
  String get productPromoOpenStore => '前往应用商店';

  @override
  String get productPromoTestFlight => 'TestFlight 内测';

  @override
  String get productPromoLearnMore => 'Pro';

  @override
  String get productPromoEmailLabel => '申请邮箱(点击复制)';

  @override
  String get productPromoCopiedToast => '邮箱已复制到剪贴板';

  @override
  String get productPromoMailUnavailable => '未检测到邮件应用,邮箱已复制到剪贴板,请打开任意邮件应用粘贴发送';

  @override
  String get productPromoEmailButton => '发送邮件';

  @override
  String get productPromoWebsiteButton => '前往官网';

  @override
  String productPromoEmailSubject(String productName) {
    return '申请内测 - $productName';
  }

  @override
  String productPromoEmailBody(String productName) {
    return '你好,\n\n我希望加入「$productName」的 Google Play 内测,我的 Google 账号邮箱是:\n\n(请填写你的 Gmail / Google 账号邮箱)\n\n谢谢!';
  }

  @override
  String get logCenterTitle => '日志中心';

  @override
  String get logCenterSubtitle => '查看应用运行日志';

  @override
  String get logCenterSearchHint => '搜索日志内容或标签...';

  @override
  String get logCenterFilterLevel => '日志级别';

  @override
  String get logCenterFilterPlatform => '平台';

  @override
  String get logCenterTotal => '全部';

  @override
  String get logCenterFiltered => '已过滤';

  @override
  String get logCenterEmpty => '暂无日志';

  @override
  String get logCenterExport => '导出';

  @override
  String get logCenterClear => '清空';

  @override
  String get logCenterExportFailed => '导出失败';

  @override
  String get logCenterClearConfirmTitle => '清空日志';

  @override
  String get logCenterClearConfirmMessage => '确定要清空所有日志吗？此操作不可恢复。';

  @override
  String get logCenterCleared => '日志已清空';

  @override
  String get logCenterCopied => '已复制到剪贴板';

  @override
  String get logCenterErrors => '错误';

  @override
  String get logCenterNoErrors => '暂无错误日志';

  @override
  String logCenterOtherLogs(int count) {
    return '还有 $count 条其他级别的日志';
  }

  @override
  String get logCenterNoMatches => '没有符合筛选条件的日志';

  @override
  String get logCenterViewAll => '查看全部日志';

  @override
  String logCenterSearchAll(int count) {
    return '在全部日志中搜索（$count）';
  }

  @override
  String get logCenterResetFilters => '清除筛选，查看全部';

  @override
  String get logShareTitle => '分享日志';

  @override
  String logShareScope(int count) {
    return '将分享全部 $count 条日志原文。';
  }

  @override
  String get logShareOriginalHint => '原文可能包含邮箱、账单内容或服务地址。';

  @override
  String get logSharePreview => '文件预览';

  @override
  String get logShareFullscreen => '全屏';

  @override
  String get logShareSend => '分享 TXT 文件';

  @override
  String get logSharePreparing => '正在准备文件…';

  @override
  String get logShareLoadFailed => '未能生成日志文件。';

  @override
  String get logShareFailed => '系统分享未打开。可以重试或保存这份文件。';

  @override
  String get logShareSaveFile => '保存文件';

  @override
  String get logShareSaveFailed => '保存失败，可以重试。';

  @override
  String get logShareSubject => 'BeeCount 运行日志';

  @override
  String get configImportExportTitle => '配置导入导出';

  @override
  String get configImportExportSubtitle => '备份和恢复应用配置';

  @override
  String get configImportExportInfoTitle => '功能说明';

  @override
  String get configImportExportInfoMessage => '此功能用于导出和导入应用配置，包括云服务配置、AI配置等。配置文件采用YAML格式，方便查看和编辑。\n\n⚠️ 配置文件包含敏感信息（如API密钥、密码等），请妥善保管。';

  @override
  String get configExportTitle => '导出配置';

  @override
  String get configExportSubtitle => '将当前配置导出为YAML文件';

  @override
  String get configExportShareSubject => 'BeeCount 配置文件';

  @override
  String get configExportSuccess => '配置导出成功';

  @override
  String get configExportFailed => '配置导出失败';

  @override
  String get configImportTitle => '导入配置';

  @override
  String get configImportSubtitle => '从YAML文件恢复配置';

  @override
  String get configImportNoFilePath => '未选择文件';

  @override
  String get configImportConfirmTitle => '确认导入';

  @override
  String get configImportSuccess => '配置导入成功';

  @override
  String get configImportFailed => '配置导入失败';

  @override
  String get configImportRestartTitle => '需要重启';

  @override
  String get configImportRestartMessage => '配置已导入，部分配置需要重启应用后生效。';

  @override
  String get configImportExportIncludesTitle => '包含的配置项';

  @override
  String configExportSavedTo(String path) {
    return '已保存至: $path';
  }

  @override
  String get configExportViewContent => '查看内容';

  @override
  String get configExportCopyContent => '复制内容';

  @override
  String get configExportContentCopied => '已复制到剪贴板';

  @override
  String get configExportReadFileFailed => '读取文件失败';

  @override
  String get configIncludeLedgers => '账本';

  @override
  String get configIncludeSupabase => 'Supabase 云服务配置';

  @override
  String get configIncludeWebdav => 'WebDAV 云服务配置';

  @override
  String get configIncludeS3 => 'S3 云服务配置';

  @override
  String get configIncludeAI => 'AI 智能识别配置';

  @override
  String get configIncludeAISubtitle => '服务商、能力绑定、模型设置等';

  @override
  String get configIncludeAppSettings => '应用设置（语言、外观、提醒、默认账户等）';

  @override
  String get configIncludeRecurringTransactions => '周期账单';

  @override
  String get configIncludeAccounts => '账户';

  @override
  String get configIncludeCategories => '分类';

  @override
  String get configIncludeTags => '标签';

  @override
  String get configIncludeBudgets => '预算';

  @override
  String get configIncludeOtherSettings => '其他设置';

  @override
  String get configIncludeOtherSettingsSubtitle => '包含云服务配置、AI配置、应用设置等';

  @override
  String get configExportSelectTitle => '选择导出内容';

  @override
  String get configExportPreviewTitle => '导出预览';

  @override
  String get configExportConfirmTitle => '确认导出';

  @override
  String get configImportSelectTitle => '选择导入内容';

  @override
  String get configImportPreviewTitle => '导入预览';

  @override
  String get ledgersConflictTitle => '同步冲突';

  @override
  String get ledgersConflictMessage => '本地和云端账本数据不一致，请选择操作：';

  @override
  String ledgersConflictLocalInfo(int count) {
    return '本地：$count 笔账单';
  }

  @override
  String ledgersConflictRemoteInfo(int count) {
    return '云端：$count 笔账单';
  }

  @override
  String ledgersConflictRemoteUpdated(String time) {
    return '云端更新：$time';
  }

  @override
  String ledgersConflictLocalFingerprint(String fp) {
    return '本地指纹：$fp';
  }

  @override
  String ledgersConflictRemoteFingerprint(String fp) {
    return '云端指纹：$fp';
  }

  @override
  String get ledgersConflictUpload => '上传到云端';

  @override
  String get ledgersConflictDownload => '下载到本地';

  @override
  String get ledgersConflictUploading => '正在上传...';

  @override
  String get ledgersConflictDownloading => '正在下载...';

  @override
  String get ledgersConflictUploadSuccess => '上传成功';

  @override
  String ledgersConflictDownloadSuccess(int inserted) {
    return '下载完成，新增 $inserted 笔账单';
  }

  @override
  String get storageManagementTitle => '存储空间管理';

  @override
  String get storageManagementSubtitle => '清理缓存释放空间';

  @override
  String get storageAIModels => 'AI模型';

  @override
  String get storageAPKFiles => '安装包';

  @override
  String get storageNoData => '无数据';

  @override
  String get storageFiles => '个文件';

  @override
  String get storageHint => '点击项目可清理对应的缓存文件';

  @override
  String get storageClearConfirmTitle => '确认清理';

  @override
  String storageClearAIModelsMessage(String size) {
    return '确定要清理所有AI模型吗？大小: $size';
  }

  @override
  String storageClearAPKMessage(String size) {
    return '确定要清理所有安装包吗？大小: $size';
  }

  @override
  String get storageClearSuccess => '清理成功';

  @override
  String get accountNoTransactions => '暂无交易记录';

  @override
  String get accountTransactionHistory => '交易记录';

  @override
  String get accountTotalBalance => '净资产';

  @override
  String get accountCurrencyLocked => '该账户已有交易记录，不允许修改币种';

  @override
  String get accountDefaultIncomeTitle => '默认收入账户';

  @override
  String get accountDefaultExpenseTitle => '默认支出账户';

  @override
  String get accountDefaultNone => '不设置';

  @override
  String get commonNotice => '提示';

  @override
  String get transferTitle => '转账';

  @override
  String get transferIconSettings => '转账图标设置';

  @override
  String get transferIconSettingsDesc => '自定义转账记录的显示图标';

  @override
  String get transferSwapAccounts => '互换转出和转入账户';

  @override
  String get transferFromAccount => '转出账户';

  @override
  String get transferToAccount => '转入账户';

  @override
  String get transferSelectAccount => '选择账户';

  @override
  String get transferCreateSuccess => '转账创建成功';

  @override
  String get transferUpdateSuccess => '转账更新成功';

  @override
  String get transferDifferentCurrencyError => '转账仅支持相同币种的账户';

  @override
  String get transferToPrefix => '转账至';

  @override
  String get transferFromPrefix => '来自';

  @override
  String get welcomeCategoryModeTitle => '选择分类模式';

  @override
  String get welcomeCategoryModeDescription => '选择更适合您使用习惯的分类方式';

  @override
  String get welcomeCategoryModeFlatTitle => '一级分类';

  @override
  String get welcomeCategoryModeFlatDescription => '简单直观，快速记账';

  @override
  String get welcomeCategoryModeFlatFeature1 => '扁平化结构，操作简单';

  @override
  String get welcomeCategoryModeFlatFeature2 => '适合习惯简单分类的用户';

  @override
  String get welcomeCategoryModeFlatFeature3 => '快速选择，高效记账';

  @override
  String get welcomeCategoryModeHierarchicalTitle => '二级分类';

  @override
  String get welcomeCategoryModeHierarchicalDescription => '精细管理，清晰明了';

  @override
  String get welcomeCategoryModeHierarchicalFeature1 => '支持父子分类层级';

  @override
  String get welcomeCategoryModeHierarchicalFeature2 => '更细致的账单归类';

  @override
  String get welcomeCategoryModeHierarchicalFeature3 => '适合需要精细管理的用户';

  @override
  String get welcomeCategoryModeNoneTitle => '不创建分类';

  @override
  String get welcomeCategoryModeNoneDescription => '完全自定义，按需添加';

  @override
  String get welcomeCategoryModeNoneFeature1 => '不预置任何分类';

  @override
  String get welcomeCategoryModeNoneFeature2 => '完全按自己需求创建';

  @override
  String get welcomeCategoryModeNoneFeature3 => '适合有特殊分类需求的用户';

  @override
  String get welcomeExistingUserTitle => '老用户？';

  @override
  String get welcomeExistingUserButton => '导入配置';

  @override
  String get welcomeImportingConfig => '正在导入配置...';

  @override
  String get welcomeImportSuccess => '配置导入成功';

  @override
  String welcomeImportFailed(String error) {
    return '配置导入失败: $error';
  }

  @override
  String get welcomeImportNoFile => '未选择文件';

  @override
  String get welcomeImportAttachmentTitle => '导入附件';

  @override
  String get welcomeImportAttachmentDesc => '检测到您导入了配置文件，是否需要导入附件文件？';

  @override
  String get welcomeImportAttachmentButton => '选择附件文件';

  @override
  String get welcomeImportAttachmentSkip => '跳过';

  @override
  String welcomeImportAttachmentSuccess(int imported) {
    return '附件导入完成：导入 $imported 个';
  }

  @override
  String welcomeImportAttachmentFailed(String error) {
    return '附件导入失败: $error';
  }

  @override
  String get welcomeImportingAttachment => '正在导入附件...';

  @override
  String get iosVersionWarningTitle => '需要 iOS 16.0 或更高版本';

  @override
  String get iosVersionWarningDesc => '截图自动记账功能使用了 iOS 16 引入的 App Intents 框架。您的设备系统版本较低，暂不支持此功能。\n\n请升级到 iOS 16 或更高版本以使用此功能。';

  @override
  String get aiChatTitle => 'AI助手';

  @override
  String get aiChatClearHistory => '清除对话历史';

  @override
  String get aiChatClearHistoryDialogTitle => '清除对话历史';

  @override
  String get aiChatClearHistoryDialogContent => '清空后将移除这段聊天记录，已记下的账单会保留。';

  @override
  String get aiChatInputHint => '例如: 买了杯咖啡35块';

  @override
  String get aiQuickCommandsTitle => '试试这些';

  @override
  String get agentSuggestionOverviewTitle => '本月收支';

  @override
  String get agentSuggestionOverviewPrompt => '总结本月收入、支出和结余。';

  @override
  String get agentSuggestionCategoryTitle => '分类占比';

  @override
  String get agentSuggestionCategoryPrompt => '本月一级分类支出占比是多少？';

  @override
  String get aiQuickCommandsOpen => '打开快捷指令';

  @override
  String get aiChatEmptyMessages => '暂无消息';

  @override
  String get aiChatEmptyCurrentLedger => '当前账本';

  @override
  String get aiChatEmptyStartTitle => '从一笔账，或一个问题开始';

  @override
  String get aiChatEmptyStartDescription => '我会基于当前账本回答，并在需要时请求你的授权。';

  @override
  String get aiChatEmptyMonthExpense => '本月支出';

  @override
  String get aiChatEmptyRecordedTransactions => '已记录交易';

  @override
  String aiChatEmptyTransactionCount(int count) {
    return '$count 笔';
  }

  @override
  String get aiChatEmptyQuestionExample => '试着问：本月哪项花得最多？';

  @override
  String get aiChatEmptyFirstTransactionTitle => '从今天的第一笔开始';

  @override
  String get aiChatEmptyFirstTransactionDescription => '直接告诉我金额和用途，我会帮你完成记账。';

  @override
  String get aiChatEmptyFirstTransactionExample => '例如：午饭花了 28 元';

  @override
  String aiChatMessagesLoadFailed(String error) {
    return '加载失败: $error';
  }

  @override
  String get aiChatThinking => '思考中...';

  @override
  String get aiChatHistoryCleared => '对话历史已清空';

  @override
  String get aiChatCopy => '复制';

  @override
  String get aiChatCopied => '已复制到剪贴板';

  @override
  String get aiChatDeleteMessageConfirm => '确定要删除这条消息吗？';

  @override
  String get aiChatMessageDeleted => '消息已删除';

  @override
  String get aiChatUndone => '已撤销';

  @override
  String get aiChatUndoFailed => '撤销失败';

  @override
  String get aiChatTransactionNotFound => '交易记录不存在';

  @override
  String get aiChatOpenEditorFailed => '打开编辑页面失败';

  @override
  String get aiChatSendFailed => '发送失败';

  @override
  String get agentRunFailed => 'AI 服务暂时不可用，请稍后重试。';

  @override
  String get agentNativeToolsUnsupported => '当前模型可以进行普通对话，但不支持读取或操作账本所需的原生工具调用。请前往“设置 > AI 设置 > 服务商管理”切换模型或运行文本模型测试。';

  @override
  String get agentTurnTimedOut => 'AI 响应超时，请稍后重试。';

  @override
  String get agentRecordIncomplete => '未识别到完整的记账信息，请补充金额和用途后重试。';

  @override
  String agentRecordCreated(int count) {
    return '已创建 $count 笔账单。';
  }

  @override
  String get agentStepsExceeded => '这次操作步骤过多，请简化后重试。';

  @override
  String agentExecutingTool(Object tool) {
    return '正在执行：$tool';
  }

  @override
  String agentToolCompleted(Object tool) {
    return '已完成：$tool';
  }

  @override
  String agentToolFailed(Object tool) {
    return '执行失败：$tool';
  }

  @override
  String get agentToolQueryTransactions => '查询交易';

  @override
  String get agentToolSpendingSummary => '汇总支出';

  @override
  String get agentToolTransactionSummary => '汇总交易';

  @override
  String get agentToolBudgetStatus => '查询预算';

  @override
  String get agentToolRecurringTransactions => '查看周期账单';

  @override
  String get agentToolRecordTransaction => '记录交易';

  @override
  String get agentToolSaveMemory => '保存记忆';

  @override
  String get agentToolForgetMemory => '遗忘记忆';

  @override
  String get agentPermissionsTitle => 'AI助手权限';

  @override
  String get agentPermissionsIntro => '在这里管理 AI助手可以执行的操作。查询类工具只读取数据，修改类工具会在执行前请求授权。';

  @override
  String get agentPermissionsReadOnlySection => '只读工具';

  @override
  String get agentPermissionsReadOnlySectionDescription => '查看账本信息，不会修改任何数据。';

  @override
  String get agentPermissionsWriteSection => '数据修改工具';

  @override
  String get agentPermissionsWriteSectionDescription => '会改变账本或本地记忆，建议保持每次询问。';

  @override
  String get agentPermissionsDefaultsActive => '所有工具都在使用默认策略';

  @override
  String agentPermissionsModifiedCount(int count) {
    return '已自定义 $count 项设置';
  }

  @override
  String get agentPermissionsRestoreDefaults => '恢复默认';

  @override
  String get agentPermissionsRestoreTitle => '恢复默认权限？';

  @override
  String get agentPermissionsRestoreDescription => '这会清除所有“始终允许”设置，并恢复每个工具的默认权限。';

  @override
  String get agentPermissionsRestoreConfirm => '恢复';

  @override
  String get agentPermissionAsk => '每次询问';

  @override
  String get agentPermissionAlwaysAllow => '始终允许';

  @override
  String get agentPermissionWaiting => '等待你的授权';

  @override
  String get agentPermissionWriteFailed => '权限设置保存失败，请重试。';

  @override
  String get agentAuthorizationPersistenceFailed => '权限保存失败，本次操作仍按你的选择处理。';

  @override
  String get agentToolQueryTransactionsDescription => '查看当前账本内指定时间范围的交易。';

  @override
  String get agentToolSpendingSummaryDescription => '汇总当前账本在指定时间范围内的支出。';

  @override
  String get agentToolTransactionSummaryDescription => '按类型、分类、标签、账户或时间周期汇总当前账本的交易。';

  @override
  String get agentToolBudgetStatusDescription => '查看当前账本的预算状态。';

  @override
  String get agentToolRecurringTransactionsDescription => '查看当前账本启用中的周期账单。';

  @override
  String get agentToolRecordTransactionDescription => '根据你发送的原始文本记录一笔交易。';

  @override
  String get agentToolSaveMemoryDescription => '保存你明确要求助手记住的内容。';

  @override
  String get agentToolForgetMemoryDescription => '删除一条已保存的本地记忆。';

  @override
  String get agentToolUnknownDescription => '执行本地 Agent 工具。';

  @override
  String get agentAuthorizationTitle => '允许 Agent 执行操作？';

  @override
  String agentAuthorizationCurrentLedger(int ledgerId) {
    return '账本：当前账本（ID $ledgerId）';
  }

  @override
  String get agentAuthorizationAllLedgers => '账本：所有可访问账本';

  @override
  String get agentAuthorizationParameters => '本次会使用的信息';

  @override
  String get agentAuthorizationNoParameters => '没有需要展示的参数。';

  @override
  String get agentAuthorizationSourceText => '原始记账文本';

  @override
  String get agentAuthorizationTimeRange => '查询时间范围';

  @override
  String get agentAuthorizationSummaryTypes => '交易类型';

  @override
  String get agentAuthorizationSummaryGroupBy => '分组方式';

  @override
  String get agentAuthorizationCategoryIds => '分类编号';

  @override
  String get agentAuthorizationTagIds => '标签编号';

  @override
  String get agentAuthorizationAccountIds => '账户编号';

  @override
  String get agentAuthorizationMemoryContent => '记忆内容';

  @override
  String get agentAuthorizationMemoryId => '记忆编号';

  @override
  String get agentAuthorizationDeny => '拒绝';

  @override
  String get agentAuthorizationAllowOnce => '本次允许';

  @override
  String get agentAuthorizationAlwaysAllow => '始终允许';

  @override
  String get billCardSuccess => '记账成功';

  @override
  String get billCardUndone => '已撤销';

  @override
  String get billCardAmount => '💰 金额';

  @override
  String get billCardCategory => '🏷️ 分类';

  @override
  String get billCardTime => '📅 时间';

  @override
  String get billCardNote => '📝 备注';

  @override
  String get billCardAccount => '💳 账户';

  @override
  String get billCardTransferAccounts => '🔁 转账账户';

  @override
  String get billCardType => '↕️ 类型';

  @override
  String get billCardExpense => '支出';

  @override
  String get billCardIncome => '收入';

  @override
  String get billCardTransfer => '转账';

  @override
  String get billCardCurrency => '💱 币种';

  @override
  String get billCardTags => '🏷️ 标签';

  @override
  String get billCardUndo => '撤销';

  @override
  String get billCardEdit => '修改';

  @override
  String get donationTitle => '捐赠';

  @override
  String get donationSubtitle => '请我喝杯咖啡';

  @override
  String get donationEntrySubtitle => '支持应用持续开发';

  @override
  String get donationDescription => '说明';

  @override
  String get donationDescriptionDetail => '感谢您使用蜜蜂记账！如果这个应用对您有帮助，欢迎请开发者喝杯咖啡作为鼓励。您的支持是我持续改进的动力。';

  @override
  String get donationNoFeatures => '注: 打赏不会解锁任何功能，所有功能继续完全免费。';

  @override
  String get donationNoProducts => '暂无可用商品';

  @override
  String get donationThankYouTitle => '感谢支持！';

  @override
  String donationThankYouMessage(String productName) {
    return '感谢您购买 $productName！您的支持对我意义重大，我会继续努力改进蜜蜂记账，让它变得更好用！';
  }

  @override
  String get aiQuickCommandFinancialHealthTitle => '财务健康分析';

  @override
  String get aiQuickCommandFinancialHealthDesc => '分析收支平衡和储蓄率';

  @override
  String get aiQuickCommandFinancialHealthPrompt => '请根据以下数据分析我的财务健康状况：\n\n[monthlyStats]\n\n[recentTrends]\n\n请从收支平衡、储蓄率、消费趋势等角度给出专业分析和建议。请用简体中文回复。';

  @override
  String get aiQuickCommandMonthlyExpenseTitle => '本月支出总结';

  @override
  String get aiQuickCommandMonthlyExpenseDesc => '月度支出分析和建议';

  @override
  String get aiQuickCommandMonthlyExpensePrompt => '请总结我本月的支出情况：\n\n[monthlyStats]\n\n[categoryStats]\n\n请分析主要支出类别，并给出节约开支的建议。请用简体中文回复。';

  @override
  String get aiQuickCommandCategoryAnalysisTitle => '分类占比分析';

  @override
  String get aiQuickCommandCategoryAnalysisDesc => '各分类支出占比和趋势';

  @override
  String get aiQuickCommandCategoryAnalysisPrompt => '请分析我的各分类支出占比：\n\n[categoryStats]\n\n请指出哪些分类支出过高，并给出优化建议。请用简体中文回复。';

  @override
  String get aiQuickCommandBudgetPlanningTitle => '预算规划建议';

  @override
  String get aiQuickCommandBudgetPlanningDesc => '基于历史数据的预算建议';

  @override
  String get aiQuickCommandBudgetPlanningPrompt => '请基于以下数据帮我制定下月预算：\n\n[monthlyStats]\n\n[recentTrends]\n\n请给出各分类的预算建议和注意事项。请用简体中文回复。';

  @override
  String get aiQuickCommandAbnormalExpenseTitle => '异常支出提醒';

  @override
  String get aiQuickCommandAbnormalExpenseDesc => '识别大额或异常支出';

  @override
  String get aiQuickCommandAbnormalExpensePrompt => '请检查我最近是否有异常支出：\n\n[recentTransactions]\n\n[monthlyStats]\n\n请指出可能的异常消费，并分析原因。请用简体中文回复。';

  @override
  String get aiQuickCommandSavingTipsTitle => '省钱小贴士';

  @override
  String get aiQuickCommandSavingTipsDesc => '根据消费习惯给建议';

  @override
  String get aiQuickCommandSavingTipsPrompt => '请根据我的消费习惯给出省钱建议：\n\n[categoryStats]\n\n[recentTrends]\n\n请提供3-5条实用的省钱技巧。请用简体中文回复。';

  @override
  String get billCardUnknownLedger => '未知账本';

  @override
  String get aiPromptEditTitle => '提示词编辑';

  @override
  String get aiPromptEditSubtitle => '自定义AI账单识别提示词';

  @override
  String get aiPromptAdvancedSettings => '高级设置';

  @override
  String get aiAdvancedSettingsDesc => '自定义账单识别提示词';

  @override
  String get aiPromptEditEntry => '提示词编辑';

  @override
  String get aiPromptEditEntryDesc => '自定义AI账单识别提示词，可分享给其他用户';

  @override
  String get aiPromptVariables => '变量说明';

  @override
  String get aiPromptVariablesHint => '点击展开查看可用变量';

  @override
  String get aiPromptContent => '提示词内容';

  @override
  String get aiPromptUnsaved => '未保存';

  @override
  String get aiPromptInputHint => '输入提示词...';

  @override
  String get aiPromptPreview => '预览';

  @override
  String get aiPromptSave => '保存';

  @override
  String get aiPromptSaved => '提示词已保存';

  @override
  String get aiPromptResetDefault => '恢复默认';

  @override
  String get aiPromptResetConfirmTitle => '恢复默认';

  @override
  String get aiPromptResetConfirmMessage => '确定要恢复默认提示词吗？您的自定义内容将会丢失。';

  @override
  String get aiPromptPasted => '已粘贴';

  @override
  String get aiPromptPreviewTitle => '提示词预览';

  @override
  String get aiPromptPreviewNote => '以上预览使用示例数据替换变量，实际运行时会使用真实数据';

  @override
  String get aiPromptVarInputSource => '输入来源描述，如\"从以下支付账单文本中\"';

  @override
  String get aiPromptVarCurrentTime => '当前日期和时间，如\"2025-01-15 14:30\"';

  @override
  String get aiPromptVarCurrentDate => '当前日期，如\"2025-01-15\"';

  @override
  String get aiPromptVarOcrText => '用户输入的文本内容';

  @override
  String get aiPromptVarCategories => '支出和收入分类列表';

  @override
  String get aiPromptVarAccounts => '用户的账户列表（可能为空）';

  @override
  String get aiModelTitle => '文本推理模型';

  @override
  String get aiVisionModelTitle => '视觉模型';

  @override
  String get aiModelFast => '快速';

  @override
  String get aiModelAccurate => '准确';

  @override
  String aiModelSwitched(String modelName) {
    return '已切换到 $modelName';
  }

  @override
  String get aiCustomBaseUrlHelper => '标准聊天补全API地址，例如 https://api.example.com/v1';

  @override
  String get aiTextModelTitle => '文本模型';

  @override
  String get aiAudioModelTitle => '语音模型';

  @override
  String get tagManageTitle => '标签管理';

  @override
  String get tagManageSubtitle => '管理交易标签';

  @override
  String get tagManageEmpty => '暂无标签';

  @override
  String get tagManageEmptyHint => '点击右上角添加标签';

  @override
  String get tagManageGenerateDefault => '生成默认标签';

  @override
  String get tagManageGenerateDefaultConfirm => '确定要生成默认标签吗？已有同名标签不会被覆盖。';

  @override
  String get tagManageGenerateDefaultSuccess => '默认标签已生成';

  @override
  String get tagEditTitle => '编辑标签';

  @override
  String get tagAddTitle => '新增标签';

  @override
  String get tagNameLabel => '标签名称';

  @override
  String get tagNameHint => '请输入标签名称';

  @override
  String get tagNameRequired => '标签名称不能为空';

  @override
  String get tagNameDuplicate => '标签名称已存在';

  @override
  String get tagColorLabel => '标签颜色';

  @override
  String get tagCreateSuccess => '标签创建成功';

  @override
  String get tagUpdateSuccess => '标签更新成功';

  @override
  String get tagDeleteConfirmTitle => '删除标签';

  @override
  String tagDeleteConfirmMessage(String name) {
    return '确定要删除标签「$name」吗？此操作不会影响已关联的交易记录。';
  }

  @override
  String get tagDeleteSuccess => '标签已删除';

  @override
  String get tagSelectTitle => '选择标签';

  @override
  String get tagSelectHint => '可多选';

  @override
  String get tagSelectCreateNew => '新建标签';

  @override
  String get tagSelectOwnerManaged => '共享账本标签由所有者管理';

  @override
  String get tagSelectRecentlyUsed => '最近使用';

  @override
  String get tagSelectAllTags => '全部标签';

  @override
  String tagTransactionCount(int count) {
    return '$count笔';
  }

  @override
  String get tagDetailTitle => '标签详情';

  @override
  String get tagDetailTotalCount => '交易笔数';

  @override
  String get tagDetailTotalExpense => '总支出';

  @override
  String get tagDetailTotalIncome => '总收入';

  @override
  String get tagDetailTransactionList => '关联交易';

  @override
  String get tagDetailNoTransactions => '暂无关联交易';

  @override
  String get tagDetailNoTransactionsHint => '使用此标签的交易将在此显示';

  @override
  String get tagNotFound => '标签不存在';

  @override
  String get tagDefaultMeituan => '美团';

  @override
  String get tagDefaultEleme => '饿了么';

  @override
  String get tagDefaultTaobao => '淘宝';

  @override
  String get tagDefaultJD => '京东';

  @override
  String get tagDefaultPDD => '拼多多';

  @override
  String get tagDefaultStarbucks => '星巴克';

  @override
  String get tagDefaultLuckin => '瑞幸咖啡';

  @override
  String get tagDefaultMcDonalds => '麦当劳';

  @override
  String get tagDefaultKFC => '肯德基';

  @override
  String get tagDefaultHema => '盒马';

  @override
  String get tagDefaultSams => '山姆';

  @override
  String get tagDefaultCostco => 'Costco';

  @override
  String get tagDefaultBusinessTrip => '出差';

  @override
  String get tagDefaultTravel => '旅行';

  @override
  String get tagDefaultDining => '聚餐';

  @override
  String get tagDefaultOnlineShopping => '网购';

  @override
  String get tagDefaultDaily => '日常';

  @override
  String get tagDefaultReimbursement => '报销';

  @override
  String get tagDefaultRefundable => '可退款';

  @override
  String get tagDefaultRefunded => '已退款';

  @override
  String get tagDefaultVoiceBilling => '语音记账';

  @override
  String get tagDefaultImageBilling => '图片记账';

  @override
  String get tagDefaultCameraBilling => '拍照记账';

  @override
  String get tagDefaultAiBilling => 'AI记账';

  @override
  String get tagShare => '分享标签';

  @override
  String get tagImport => '导入标签';

  @override
  String get tagClearUnused => '清理未使用';

  @override
  String tagShareSuccess(String path) {
    return '已保存到 $path';
  }

  @override
  String get tagShareSubject => 'BeeCount 标签配置';

  @override
  String get tagShareFailed => '分享失败';

  @override
  String get tagImportInvalidFile => '请选择 YAML 配置文件';

  @override
  String get tagImportNoTags => '文件中没有标签数据';

  @override
  String get tagImportModeTitle => '选择导入模式';

  @override
  String get tagImportModeMerge => '合并';

  @override
  String get tagImportModeMergeDesc => '保留现有标签，新增不存在的';

  @override
  String get tagImportModeOverwrite => '覆盖';

  @override
  String get tagImportModeOverwriteDesc => '清空未使用标签后导入';

  @override
  String get tagImportSuccess => '导入成功';

  @override
  String get tagImportFailed => '导入失败';

  @override
  String get tagClearUnusedEmpty => '没有未使用的标签';

  @override
  String get tagClearUnusedTitle => '清理未使用标签';

  @override
  String tagClearUnusedMessage(int count) {
    return '确定要删除 $count 个未使用的标签吗？';
  }

  @override
  String tagClearUnusedSuccess(int count) {
    return '已删除 $count 个标签';
  }

  @override
  String get tagClearUnusedFailed => '清理失败';

  @override
  String get homeSwitchLedger => '选择账本';

  @override
  String get homeManageLedgers => '管理账本';

  @override
  String get budgetTitle => '预算管理';

  @override
  String get budgetShowOnHome => '在首页显示预算';

  @override
  String get budgetEmptyHint => '还没有设置预算';

  @override
  String get budgetAddTotal => '添加总预算';

  @override
  String get budgetPeriodUnavailable => '当期未保存预算';

  @override
  String get allocationTitle => '分类与分摊';

  @override
  String get allocationSplit => '拆分分类';

  @override
  String get allocationPayer => '付款人';

  @override
  String get allocationShare => '承担人';

  @override
  String get allocationAuthor => '记账人';

  @override
  String get allocationActual => '实付';

  @override
  String get allocationProportional => '退款按比例分配';

  @override
  String get allocationPriority => '退款优先冲减';

  @override
  String get allocationRule => '各组金额须分别等于实付，账户只扣款一次。相同姓名合并统计。';

  @override
  String get allocationInvalid => '请检查分类和分摊，名称不能重复，各组合计须等于实付。';

  @override
  String get allocationUnassigned => '未指定';

  @override
  String get backupPurpose => 'CSV 适合阅读。ZIP 另含账本备份，保留拆分、回款关系、历史汇率和排除标记。备份不含登录凭据、同步队列或 AI 对话。';

  @override
  String get backupVerify => '隔离试恢复';

  @override
  String get backupVerified => '试恢复已核对交易、账户余额和回款关联。当前账本未改变。';

  @override
  String get backupFailed => '试恢复未通过，请保留原数据。';

  @override
  String get backupPartial => '有文件缺失，此备份不完整。';

  @override
  String get conflictReview => '核对同步冲突';

  @override
  String get conflictSubmitted => '本机提交';

  @override
  String get conflictCurrent => '当前版本';

  @override
  String get conflictKeep => '保留当前版本';

  @override
  String get conflictDraft => '保留为本地草稿';

  @override
  String get conflictApply => '重新应用勾选项';

  @override
  String get conflictHelp => '只勾选要找回的字段。其他差异可保留在草稿中。';

  @override
  String get conflictStale => '版本已变化或有关联款项，请重新核对。';

  @override
  String get conflictDiscard => '确认保留当前版本并移除此冲突草稿？';

  @override
  String get conflictMoney => '金额';

  @override
  String get conflictTime => '记账时间';

  @override
  String get conflictNote => '备注';

  @override
  String get budgetProjectedExcess => '按当前速度预计超支';

  @override
  String get budgetNoPostings => '本期没有相关支出';

  @override
  String get budgetReturned => '已退回';

  @override
  String get budgetUsageBasis => '按实付扣除回款，另排除待报销和不计预算的支出。转账手续费计入净支出，不占预算。';

  @override
  String get backupVerifiedAt => '最近试恢复';

  @override
  String get backupMissingList => '缺失文件见压缩包中的 missing_files.csv。';

  @override
  String get backupCheckDetails => '试恢复明细';

  @override
  String get budgetMonthlyBudget => '本月预算';

  @override
  String get budgetUsed => '已用';

  @override
  String get budgetRemaining => '剩余';

  @override
  String get budgetReserveToggle => '预留本期周期支出';

  @override
  String get budgetReserved => '周期支出预留';

  @override
  String get budgetDisposable => '可支配';

  @override
  String get budgetReserveUnavailable => '暂时无法估算本期周期支出';

  @override
  String get budgetReserveDetails => '明细';

  @override
  String get budgetReserveTitle => '本期预留明细';

  @override
  String get budgetReservePending => '尚未入账';

  @override
  String budgetReserveCount(int count) {
    return '共 $count 笔 · 合计';
  }

  @override
  String get budgetReserveTotal => '合计';

  @override
  String get budgetReserveEmpty => '本期没有待入账的周期支出';

  @override
  String get budgetReserveNoItems => '当前服务仅提供预留合计，暂时无法查看明细。';

  @override
  String budgetReserveDays(int days) {
    return '剩余 $days 天（含今天）';
  }

  @override
  String budgetDaysRemaining(int days) {
    return '剩余 $days 天';
  }

  @override
  String budgetDailyAvailable(String amount) {
    return '日均可用 $amount';
  }

  @override
  String get budgetCategoryBudgets => '分类预算';

  @override
  String get budgetEditTitle => '编辑预算';

  @override
  String get budgetAddTitle => '添加预算';

  @override
  String get budgetTypeTotalLabel => '总预算';

  @override
  String get budgetTypeCategoryLabel => '分类预算';

  @override
  String get budgetAmountLabel => '预算金额';

  @override
  String get budgetAmountHint => '请输入预算金额';

  @override
  String get budgetCategoryLabel => '选择分类';

  @override
  String get budgetCategoryHint => '请选择预算分类';

  @override
  String get budgetStartDayLabel => '起始日';

  @override
  String get budgetPeriodLabel => '周期';

  @override
  String get budgetSaveSuccess => '预算保存成功';

  @override
  String get budgetDeleteConfirm => '确定删除此预算？';

  @override
  String get budgetDeleteSuccess => '预算已删除';

  @override
  String get attachmentAdd => '添加图片';

  @override
  String get attachmentTakePhoto => '拍照';

  @override
  String get attachmentChooseFromGallery => '从相册选择';

  @override
  String get attachmentMaxReached => '已达到最大附件数量';

  @override
  String get attachmentDeleteConfirm => '确定删除此附件？';

  @override
  String attachmentCount(int count) {
    return '$count张图片';
  }

  @override
  String get commonDeleted => '已删除';

  @override
  String get attachmentExportTitle => '导出附件';

  @override
  String get attachmentExportSubtitle => '将所有附件打包导出为压缩文件';

  @override
  String get attachmentImportTitle => '导入附件';

  @override
  String get attachmentImportSubtitle => '从压缩文件导入附件';

  @override
  String get attachmentExportEmpty => '没有附件需要导出';

  @override
  String attachmentExportProgress(int current, int total) {
    return '正在导出附件 ($current/$total)';
  }

  @override
  String attachmentExportProgressDetail(int attachmentCount, int iconCount, int current, int total) {
    return '正在导出 $attachmentCount 个附件 + $iconCount 个图标 ($current/$total)';
  }

  @override
  String get attachmentExportSuccess => '附件导出成功';

  @override
  String attachmentExportSavedTo(String path) {
    return '已保存到: $path';
  }

  @override
  String get attachmentImportConflictStrategy => '冲突处理策略';

  @override
  String get attachmentImportConflictSkip => '跳过已存在的附件';

  @override
  String get attachmentImportConflictOverwrite => '覆盖已存在的附件';

  @override
  String attachmentImportProgress(int current, int total) {
    return '正在导入附件 ($current/$total)';
  }

  @override
  String attachmentImportResult(int imported, int skipped, int overwritten, int failed) {
    return '导入 $imported 张，跳过 $skipped 张，覆盖 $overwritten 张，失败 $failed 张';
  }

  @override
  String get attachmentImportFailed => '附件导入失败';

  @override
  String attachmentArchiveInfo(int count, String date) {
    return '$count 个附件，导出于 $date';
  }

  @override
  String get attachmentStartImport => '开始导入';

  @override
  String get attachmentPreview => '预览附件';

  @override
  String attachmentPreviewSubtitle(int count) {
    return '共 $count 张图片';
  }

  @override
  String get attachmentPreviewEmpty => '暂无附件';

  @override
  String get attachmentExportPreviewTitle => '导出预览';

  @override
  String get attachmentImportPreviewTitle => '导入预览';

  @override
  String get shortcutsGuide => '快捷指令';

  @override
  String get shortcutsGuideDesc => '快速打开语音、拍照等记账方式';

  @override
  String get shortcutsIntroTitle => '快速记账';

  @override
  String get shortcutsIntroDesc => '使用快捷指令，可以在桌面直接打开语音记账、拍照记账等功能，无需先打开 App。';

  @override
  String get availableShortcuts => '可用快捷指令';

  @override
  String get shortcutVoice => '语音记账';

  @override
  String get shortcutVoiceDesc => '通过语音快速记录账单';

  @override
  String get shortcutImage => '图片记账';

  @override
  String get shortcutImageDesc => '从相册选择图片识别账单';

  @override
  String get shortcutCamera => '拍照记账';

  @override
  String get shortcutCameraDesc => '拍照识别账单';

  @override
  String get shortcutNewExpense => '快捷记支出';

  @override
  String get shortcutNewExpenseDesc => '直接打开支出记账页面';

  @override
  String get shortcutNewIncome => '快捷记收入';

  @override
  String get shortcutNewIncomeDesc => '直接打开收入记账页面';

  @override
  String get shortcutNewTransfer => '快捷记转账';

  @override
  String get shortcutNewTransferDesc => '直接打开转账记账页面';

  @override
  String get shortcutUrlCopied => '链接已复制到剪贴板';

  @override
  String get howToAddShortcut => '如何添加快捷指令';

  @override
  String get iosShortcutStep1 => '打开「快捷指令」App';

  @override
  String get iosShortcutStep2 => '点击右上角「+」新建快捷指令';

  @override
  String get iosShortcutStep3 => '添加「打开 URL」操作';

  @override
  String get iosShortcutStep4 => '粘贴上方复制的链接（如 beecount://voice）';

  @override
  String get iosShortcutStep5 => '保存后，可添加到桌面使用';

  @override
  String get androidShortcutStep1 => '下载支持创建快捷方式的应用（如 Shortcut Maker）';

  @override
  String get androidShortcutStep2 => '选择「URL 快捷方式」';

  @override
  String get androidShortcutStep3 => '粘贴上方复制的链接（如 beecount://voice）';

  @override
  String get androidShortcutStep4 => '设置图标和名称后添加到桌面';

  @override
  String get shortcutsTip => '小贴士';

  @override
  String get shortcutsTipDesc => '快捷指令需要配合 AI 功能使用。请确保已开启智能识别并配置好 API Key。';

  @override
  String get shortcutOpenShortcutsApp => '打开快捷指令 App';

  @override
  String get shortcutAutoAdd => '自动记账接口';

  @override
  String get shortcutAutoAddDesc => '通过 URL 参数自动创建账单，适合与快捷指令、自动化工具配合使用。';

  @override
  String get shortcutAutoAddExample => '示例链接：';

  @override
  String get shortcutAutoAddParams => '支持的参数：';

  @override
  String get shortcutParamAmount => '金额（必填）';

  @override
  String get shortcutParamType => '类型：expense（支出）/ income（收入）/ transfer（转账）';

  @override
  String get shortcutParamCategory => '分类名称（需与App中已有分类匹配）';

  @override
  String get shortcutParamNote => '备注';

  @override
  String get shortcutParamAccount => '账户名称（需与App中已有账户匹配）';

  @override
  String get shortcutParamTags => '标签（多个用逗号分隔）';

  @override
  String get shortcutParamDate => '日期（ISO格式，如 2024-01-15）';

  @override
  String get quickActionImage => '图片记账';

  @override
  String get quickActionCamera => '拍照记账';

  @override
  String get quickActionVoice => '语音记账';

  @override
  String get quickActionAiChat => 'AI 小助手';

  @override
  String get calendarTitle => '日历';

  @override
  String get recordingDayBeforeYesterday => '前天';

  @override
  String get recordingAddTime => '添加时间';

  @override
  String get recordingDateOnly => '仅保留日期';

  @override
  String get recordingDateTime => '日期与时间';

  @override
  String get recordingSwitchLedger => '切换账本';

  @override
  String get recordingSaveNextShort => '再记';

  @override
  String get recordingLedgerCurrencyChange => '新账本的本位币不同，切换后需要重新填写金额和相关费用。日期、备注和附件会保留。';

  @override
  String get recordingLedgerAmountReset => '账本币种已变更，请重新填写金额。';

  @override
  String get recordingLedgerCheckFields => '部分分类、账户或标签在此账本不可用，请检查并重新选择。';

  @override
  String get recordingLedgerSwitchFailed => '无法切换账本，输入已保留。';

  @override
  String get calendarToday => '今天';

  @override
  String get calendarNoTransactions => '当天无交易';

  @override
  String get calendarAddTransaction => '在该日记账';

  @override
  String get calendarAddTransactionTooltip => '添加该日记账';

  @override
  String get commonUncategorized => '未分类';

  @override
  String get commonSaved => '已保存';

  @override
  String get aiProviderManageTitle => '服务商管理';

  @override
  String get aiProviderManageSubtitle => '管理AI服务商配置';

  @override
  String get aiProviderAdd => '添加服务商';

  @override
  String get aiProviderBuiltIn => '内置';

  @override
  String get aiProviderEmpty => '暂无服务商配置';

  @override
  String get aiProviderNoApiKey => '未配置 API Key';

  @override
  String get aiProviderTapToEdit => '点击编辑';

  @override
  String get aiProviderDeleteTitle => '删除服务商';

  @override
  String aiProviderDeleteConfirm(String name) {
    return '确定删除服务商「$name」吗？使用该服务商的能力将自动切换到默认服务商。';
  }

  @override
  String get aiProviderDeleted => '服务商已删除';

  @override
  String get aiProviderEditTitle => '编辑服务商';

  @override
  String get aiProviderAddTitle => '添加服务商';

  @override
  String get aiProviderBasicInfo => '基本信息';

  @override
  String get aiProviderName => '服务商名称';

  @override
  String get aiProviderNameHint => '如：硅基流动、DeepSeek';

  @override
  String get aiProviderNameRequired => '请输入服务商名称';

  @override
  String get aiProviderBaseUrlRequired => '请输入 Base URL';

  @override
  String get aiProviderModels => '模型配置';

  @override
  String get aiProviderModelsHint => '留空的能力将无法使用该服务商';

  @override
  String get aiCapabilityText => '文本';

  @override
  String get aiCapabilityVision => '视觉';

  @override
  String get aiCapabilitySpeech => '语音';

  @override
  String get aiCapabilitySelectTitle => '能力绑定';

  @override
  String get aiCapabilitySelectSubtitle => '为每个AI能力选择服务商';

  @override
  String get aiCapabilityTextChat => '文本对话';

  @override
  String get aiCapabilityTextChatDesc => '用于AI对话和文本账单提取';

  @override
  String get aiCapabilityImageUnderstand => '图片理解';

  @override
  String get aiCapabilityImageUnderstandDesc => '用于图片账单识别';

  @override
  String get aiCapabilitySpeechToText => '语音转文字';

  @override
  String get aiCapabilitySpeechToTextDesc => '用于语音记账';

  @override
  String get aiProviderTestRun => '点击测试';

  @override
  String get aiProviderTestRunning => '测试中...';

  @override
  String get aiProviderTestSuccess => '测试通过';

  @override
  String get aiProviderTestFailed => '测试失败';

  @override
  String get aiProviderTestAll => '一键测试全部';

  @override
  String get aiProviderTestAllRetry => '重新测试';

  @override
  String get aiModelInputHelper => '留空则使用默认模型';

  @override
  String get syncPreviewTitle => '同步预览';

  @override
  String get syncPreviewSelectAll => '全选';

  @override
  String get syncPreviewDeselectAll => '取消全选';

  @override
  String get syncPreviewAdded => '新增';

  @override
  String get syncPreviewModified => '修改';

  @override
  String get syncPreviewDeleted => '删除';

  @override
  String syncPreviewAddedCount(int count) {
    return '新增 $count 条';
  }

  @override
  String syncPreviewModifiedCount(int count) {
    return '修改 $count 条';
  }

  @override
  String syncPreviewDeletedCount(int count) {
    return '删除 $count 条';
  }

  @override
  String syncPreviewApply(int count) {
    return '应用 $count 项';
  }

  @override
  String get syncPreviewEmpty => '云端数据与本地一致，无需同步';

  @override
  String get syncPreviewOldFormat => '云端数据格式较旧，将执行全量替换';

  @override
  String get syncPreviewOldFormatMessage => '云端数据不包含同步标识，无法逐条对比。将清空当前账本数据并从云端重新导入。';

  @override
  String syncPreviewApplied(int count) {
    return '已应用 $count 项变更';
  }

  @override
  String get cloudSyncGuideTitle => '云同步使用指南';

  @override
  String get cloudSyncGuideGotIt => '我知道了';

  @override
  String get cloudSyncGuideHowItWorks => '工作原理';

  @override
  String get cloudSyncGuideHowItem1 => '上传：将当前账本的全部数据打包上传到云端，覆盖云端旧数据';

  @override
  String get cloudSyncGuideHowItem2 => '下载：从云端拉取数据，与本地逐条对比差异，你可以选择要同步哪些变更';

  @override
  String get cloudSyncGuideHowItem3 => '云端始终只保存最后一次上传的完整快照，不保留历史版本';

  @override
  String get cloudSyncGuideCorrect => '正确的使用方式';

  @override
  String get cloudSyncGuideCorrectItem1 => '同一时间只在一台设备上记账，完成后上传';

  @override
  String get cloudSyncGuideCorrectItem2 => '切换设备前，先在新设备上下载同步';

  @override
  String get cloudSyncGuideCorrectItem3 => '下载时仔细查看预览，确认每条变更再应用';

  @override
  String get cloudSyncGuideCorrectItem4 => '养成「编辑→上传→切换设备→下载→编辑」的习惯';

  @override
  String get cloudSyncGuideWrong => '应避免的用法';

  @override
  String get cloudSyncGuideWrongItem1 => '两台设备同时编辑同一个账本，后上传的会覆盖先上传的改动';

  @override
  String get cloudSyncGuideWrongItem2 => '上传后立刻在另一台设备下载，文件服务可能有几秒到几分钟的同步延迟，等一会再试';

  @override
  String get cloudSyncGuideWrongItem3 => '长时间不同步后一次性下载大量变更，容易遗漏需要处理的差异';

  @override
  String get cloudSyncGuideLimitations => '已知限制';

  @override
  String get cloudSyncGuideLimitItem1 => '非实时同步：需要手动点击上传和下载';

  @override
  String get cloudSyncGuideLimitItem2 => '无冲突合并：不会自动合并两端的修改，以最后上传的为准';

  @override
  String get cloudSyncGuideLimitItem3 => '文件服务延迟：上传后云端文件可能需要几秒到几分钟才能被其他设备读取，取决于你使用的云服务';

  @override
  String get cloudSyncGuideLimitItem4 => '不含附件：交易的图片附件不参与同步，需通过数据管理单独导出';

  @override
  String get mineMultiDeviceSyncTitle => '多设备同步';

  @override
  String get mineMultiDeviceSyncSubtitle => '进入页面时自动检查云端变更';

  @override
  String get appLockTitle => '应用锁';

  @override
  String get appLockDesc => 'PIN码与生物识别保护隐私';

  @override
  String get appLockEnable => '启用应用锁';

  @override
  String get appLockEnableDesc => '启动和切回应用时需要验证身份';

  @override
  String get appLockSetPin => '设置密码';

  @override
  String get appLockChangePin => '修改密码';

  @override
  String get appLockVerifyPin => '验证密码';

  @override
  String get appLockVerifyCurrentPin => '请输入当前密码';

  @override
  String get appLockSetNewPin => '请设置新密码';

  @override
  String get appLockConfirmPin => '请再次输入密码';

  @override
  String get appLockEnterPin => '请输入密码';

  @override
  String get appLockIncorrectPin => '密码错误，请重试';

  @override
  String get appLockMismatch => '两次密码不一致，请重新设置';

  @override
  String get appLockPinSetSuccess => '密码设置成功';

  @override
  String get appLockDisabled => '应用锁已关闭';

  @override
  String get appLockBiometric => '生物识别解锁';

  @override
  String get appLockBiometricDesc => '使用Face ID或指纹快速解锁';

  @override
  String get appLockBiometricReason => '请验证身份以解锁蜜蜂记账';

  @override
  String get appLockTimeout => '自动锁定时间';

  @override
  String get appLockTimeoutImmediate => '立即';

  @override
  String get appLockTimeout1Min => '1分钟后';

  @override
  String get appLockTimeout5Min => '5分钟后';

  @override
  String get appLockTimeout15Min => '15分钟后';

  @override
  String get creditCardSettings => '信用卡设置';

  @override
  String get accountTabValuation => '估值账户';

  @override
  String get creditCardDaysRequired => '请选择账单日和还款日';

  @override
  String get creditLimit => '信用额度';

  @override
  String get creditLimitHint => '请输入信用额度';

  @override
  String get billingDay => '账单日';

  @override
  String get paymentDueDay => '还款日';

  @override
  String get creditUsed => '已用额度';

  @override
  String get creditAvailable => '估算可用';

  @override
  String get creditCardOwed => '当前欠款';

  @override
  String dayOfMonth(int day) {
    return '每月$day日';
  }

  @override
  String get creditCardReminderTitle => '还款提醒';

  @override
  String get creditCardReminderDesc => '首页持续提醒，上午 10 点发送通知';

  @override
  String get creditCardReminderPaid => '已还款';

  @override
  String get creditCardReminderOnDueDay => '到期日';

  @override
  String creditCardReminderDaysBefore(int days) {
    return '提前$days天';
  }

  @override
  String get creditCardInitialBalanceHint => '当前欠款（填负数）';

  @override
  String get selectDay => '选择日期';

  @override
  String get accountBankName => '开户行';

  @override
  String get accountBankNameHint => '例如：工商银行';

  @override
  String get accountCardLastFour => '卡号后四位';

  @override
  String get accountCardLastFourHint => '例如：1234';

  @override
  String get accountNote => '备注';

  @override
  String get accountNoteHint => '添加备注信息';

  @override
  String get accountMetaInfo => '账户信息';

  @override
  String get accountBalanceTrend => '余额趋势';

  @override
  String get accountCategoryBreakdown => '分类统计';

  @override
  String get accountCategoryExpense => '支出';

  @override
  String get accountCategoryIncome => '收入';

  @override
  String get accountNoMoreData => '没有更多数据了';

  @override
  String get totalAssets => '总资产';

  @override
  String get totalLiabilities => '总负债';

  @override
  String get assetAccounts => '资产账户';

  @override
  String get liabilityAccounts => '负债账户';

  @override
  String get assetComposition => '资产构成';

  @override
  String get accountTypeInvestment => '投资理财';

  @override
  String get accountTypeLoan => '贷款';

  @override
  String get accountTypeReceivable => '应收款';

  @override
  String get accountTypeRealEstate => '不动产';

  @override
  String get accountTypeVehicle => '车辆';

  @override
  String get accountTypeInsurance => '保险';

  @override
  String get accountTypeSocialFund => '公积金/社保';

  @override
  String get valuationCurrentValue => '当前估值';

  @override
  String get valuationCurrentDebt => '当前欠款';

  @override
  String get valuationUpdateValue => '更新估值';

  @override
  String get valuationUpdateDebt => '更新欠款';

  @override
  String valuationLastUpdated(String date) {
    return '上次更新: $date';
  }

  @override
  String get valuationAccountHint => '请输入当前估值';

  @override
  String get valuationDebtHint => '请输入当前欠款金额';

  @override
  String get accountGroupTradable => '日常账户';

  @override
  String get accountGroupValuation => '资产/负债';

  @override
  String creditCardBillingInfo(int billingDay, int paymentDueDay) {
    return '每月$billingDay日出账 · $paymentDueDay日还款';
  }

  @override
  String creditCardDaysUntilPayment(int days) {
    return '距还款日还有$days天';
  }

  @override
  String get creditCardPaymentDueToday => '今天是还款日';

  @override
  String get creditCardQuickRepay => '记一笔还款';

  @override
  String get budgetManagement => '预算管理';

  @override
  String get budgetManagementDesc => '设置月度预算，控制支出';

  @override
  String get budgetSetupHint => '设置预算，轻松掌控每月开支';

  @override
  String get budgetSetupAction => '去设置';

  @override
  String get cloudSyncRestorePending => '正在恢复云端数据，已暂停上传。请稍后重试同步。';

  @override
  String cloudSyncPageFailed(int changeId) {
    return '同步未完成，变更 #$changeId 未能保存。已保留进度，请重试。';
  }

  @override
  String cloudSyncPushConflicts(int count) {
    return '发现 $count 项版本冲突。';
  }

  @override
  String cloudSyncPushUnconfirmed(int count) {
    return '$count 项变更尚未得到确认，已保留待传。';
  }

  @override
  String get syncHealthTitle => '同步状态';

  @override
  String get cloudSyncHelpTitle => '同步说明 · 为什么有时同步不动？';

  @override
  String get cloudSyncHelpModesTitle => '三种同步方式';

  @override
  String get cloudSyncHelpModesBody => '• 增量同步（日常自动）：记一笔 / 改一笔后，只把这条变化自动上传下载，快、无需手动操作 —— 平时一直在跑的就是它。\n• 全量上传：首次开启云同步、或云端还没有这个账本的数据时，把本地全部数据一次性推上云。\n• 全量下载：换新设备、重装、或本地为空时，从云端把全部数据拉下来。';

  @override
  String get cloudSyncHelpWhenFullTitle => '什么时候才会走全量？';

  @override
  String get cloudSyncHelpWhenFullBody => '全量只在某一端数据为空时才会自动触发（首次开启云同步 / 换新设备 / 重装 / 清空了本地或云端数据）。只要两端都有数据，之后一直走增量，不会无故重来。想强制重新全量同步，得先清空对应端的数据。';

  @override
  String get cloudSyncHelpStuckTitle => '为什么有时同步不动 / 卡住';

  @override
  String get cloudSyncHelpStuckBody => '• 全量上传 / 下载不支持断点续传：中途断网、或 App 被切到后台被系统杀掉，会从头重来，不会接着传。数据多时请用稳定网络（建议 Wi-Fi）耐心等它跑完，别中途切走。\n• 增量同步是断点安全的，日常同步不受影响。';

  @override
  String get cloudSyncHelpTroubleshootTitle => '排查办法';

  @override
  String get cloudSyncHelpTroubleshootBody => '• 先在本页下拉做一次「深度检测」，对比本地与云端差异。\n• 仍有问题，去「日志中心」查看同步日志（含失败原因），方便反馈。';

  @override
  String get cloudSyncHelpOpenLogCenter => '打开日志中心';

  @override
  String syncHealthCheckFailed(String msg) {
    return '检测失败：$msg';
  }

  @override
  String get syncHealthHasDiff => '本地与云端数据仍有差异';

  @override
  String get syncHealthInSync => '本地与云端一致';

  @override
  String get syncHealthGroupCurrentLedger => '当前账本';

  @override
  String get syncHealthGroupAll => '全部账本';

  @override
  String get syncHealthRowTx => '交易';

  @override
  String get syncHealthRowAttachment => '附件';

  @override
  String get syncHealthRowCategoryIcon => '分类图标';

  @override
  String get syncHealthRowBudget => '预算';

  @override
  String get syncHealthRowAccount => '账户';

  @override
  String get syncHealthRowCategory => '分类';

  @override
  String get syncHealthRowTag => '标签';

  @override
  String get syncHealthRowUnpushed => '未推送变更';

  @override
  String syncHealthRecentConflicts(int count) {
    return '有 $count 项近期冲突或已保留的草稿，点此核对。';
  }

  @override
  String syncHealthValue(int local, int remote) {
    return '本地 $local · 云端 $remote';
  }

  @override
  String syncHealthValueRemoteMissing(int local) {
    return '本地 $local · 云端 —';
  }

  @override
  String get twofaChallengeTitle => '二次验证';

  @override
  String get twofaMethodTotp => '动态码';

  @override
  String get twofaMethodRecovery => '恢复码';

  @override
  String get twofaTotpHint => '请输入 authenticator app(Google Authenticator / 1Password / Authy 等)上的 6 位动态码。';

  @override
  String get twofaRecoveryHint => '请输入启用 2FA 时保存的恢复码(如 abcd-efgh),每个码只能使用一次。';

  @override
  String get twofaTotpInputPlaceholder => '输入 6 位动态码';

  @override
  String get twofaRecoveryInputPlaceholder => '输入恢复码';

  @override
  String twofaCountdown(String time) {
    return '剩余时间 $time';
  }

  @override
  String get twofaVerifyButton => '验证';

  @override
  String get twofaStatusTitle => '二次验证';

  @override
  String get twofaStatusEnabled => '已启用 ✓';

  @override
  String get twofaStatusDisabled => '未启用';

  @override
  String twofaStatusEnabledAt(String date) {
    return '启用于 $date';
  }

  @override
  String get twofaStatusManageHint => '请前往 Web 端管理(启用 / 禁用 / 重新生成恢复码)';

  @override
  String get twofaStatusOpenWeb => '前往 Web 端启用 →';

  @override
  String get sharedRoleOwner => '所有者';

  @override
  String get sharedRoleEditor => '编辑者';

  @override
  String get sharedRoleViewer => '查看者';

  @override
  String get commonCopied => '已复制';

  @override
  String get commonRemove => '移除';

  @override
  String get sharedJoinPageTitle => '加入共享账本';

  @override
  String get sharedJoinPageSubtitle => '输入邀请码或点击对方分享的链接';

  @override
  String get sharedJoinEnterCode => '输入邀请码';

  @override
  String get sharedJoinEnterCodeHint => '邀请码 6 位,全大写字母数字。也可直接点击邀请方分享的短链跳过此步。';

  @override
  String get sharedJoinPreviewButton => '验证邀请码';

  @override
  String get sharedJoinAcceptButton => '加入账本';

  @override
  String sharedJoinInvitedBy(String name) {
    return '$name 邀请你加入';
  }

  @override
  String sharedJoinRoleLine(String role) {
    return '角色:$role';
  }

  @override
  String sharedJoinExpiresInMinutes(int n) {
    return '有效期还剩 $n 分钟';
  }

  @override
  String sharedJoinExpiresInHours(int n) {
    return '有效期还剩 $n 小时';
  }

  @override
  String sharedJoinExpiresInDays(int n) {
    return '有效期还剩 $n 天';
  }

  @override
  String sharedJoinSuccess(String name) {
    return '已加入「$name」';
  }

  @override
  String get sharedJoinCodeFormatError => '邀请码格式不对,请输入 6 位字母数字';

  @override
  String get sharedJoinInvalidOrExpired => '邀请码无效或已过期,请向邀请人索取新码';

  @override
  String get sharedJoinAlreadyMember => '你已经是该账本成员';

  @override
  String get sharedJoinMemberLimit => '该账本成员已满,请联系账本所有者';

  @override
  String get sharedInvitePageTitle => '邀请新成员';

  @override
  String get sharedInviteFormRole => '角色';

  @override
  String get sharedInviteFormExpiry => '有效期';

  @override
  String sharedInviteExpiryHours(int n) {
    return '$n 小时';
  }

  @override
  String sharedInviteExpiryDays(int n) {
    return '$n 天';
  }

  @override
  String get sharedInviteGenerate => '生成邀请码';

  @override
  String get sharedInviteGenerateAnother => '生成另一个邀请码';

  @override
  String get sharedInviteCopyCode => '复制邀请码';

  @override
  String get sharedInviteCopyLink => '复制链接';

  @override
  String get sharedInviteShareLink => '分享给好友';

  @override
  String sharedInviteExpiresAt(String dt) {
    return '邀请将在 $dt 失效';
  }

  @override
  String get sharedInviteWarning => '⚠️ 不要把邀请码发到公开群 / 朋友圈。拿到码的任何人都可加入账本;泄露后请到成员管理页撤销并重新生成。';

  @override
  String get sharedInviteInstruction => '把邀请码或短链发给对方。对方装上 BeeCount 后,点击链接或在「我的 → 加入共享账本」输入码即可加入。';

  @override
  String sharedInviteShareText(String ledger, String code, String url) {
    return '邀请你加入 BeeCount 共享账本「$ledger」\n\n邀请码:$code\n链接:$url\n\n点击链接或在 BeeCount → 我的 → 加入共享账本输入此码即可。';
  }

  @override
  String get sharedMembersPageTitle => '成员管理';

  @override
  String get sharedMembersYou => '你';

  @override
  String get sharedMembersInviteCta => '邀请新成员';

  @override
  String get sharedMembersLeaveCta => '退出账本';

  @override
  String get sharedMembersLeaveTitle => '退出账本';

  @override
  String sharedMembersLeaveConfirm(String name) {
    return '退出「$name」后将无法再访问其中的交易。确定继续吗?';
  }

  @override
  String get sharedMembersLeaveDone => '已退出账本';

  @override
  String get sharedMembersRemoveTitle => '移除成员';

  @override
  String get sharedMembersRemoveCta => '移除该成员';

  @override
  String sharedMembersRemoveConfirm(String name) {
    return '确定移除 $name?ta 将立即失去对该账本的访问。';
  }

  @override
  String get sharedMembersRemoved => '已移除成员';

  @override
  String get sharedMembersTransferTitle => '转让所有权';

  @override
  String get sharedMembersTransferTo => '转让给该成员';

  @override
  String sharedMembersTransferConfirm(String name) {
    return '把账本所有权转给 $name?你将变为编辑者,无法再邀请人 / 改账本名 / 删账本。';
  }

  @override
  String get sharedMembersTransferConfirmCta => '确认转让';

  @override
  String get sharedMembersTransferDone => '已转让所有权';

  @override
  String sharedTxRecordedBy(String name) {
    return '$name 记的';
  }

  @override
  String sharedTxCreatedBy(String name) {
    return '$name 创建';
  }

  @override
  String sharedTxEditedBy(String name) {
    return '$name 最后编辑';
  }

  @override
  String sharedTxCreatedAndEditedBy(String name) {
    return '$name 创建并编辑';
  }

  @override
  String get sharedRequiresCloudSync => '请先启用云同步';

  @override
  String get sharedMembersStatsTitle => '成员收支';

  @override
  String get sharedMembersStatsEmpty => '本期暂无记账';

  @override
  String get sharedMembersStatsLoading => '加载中…';

  @override
  String get sharedMembersStatsIncome => '总收入';

  @override
  String get sharedMembersStatsExpense => '总支出';

  @override
  String sharedMembersStatsTxCount(int count) {
    return '$count笔';
  }

  @override
  String get maintenanceOrphanCleanupTitle => '数据清理';

  @override
  String get maintenanceOrphanCleanupSubtitle => '检查并清理本地孤儿数据';

  @override
  String get maintenanceOrphanRescan => '重新扫描';

  @override
  String get maintenanceOrphanEmpty => '本地数据干净,未发现孤儿数据';

  @override
  String get maintenanceOrphanGroupDb => '数据库孤儿';

  @override
  String get maintenanceOrphanGroupFile => '磁盘文件孤儿';

  @override
  String get maintenanceOrphanGroupSync => '同步状态孤儿';

  @override
  String maintenanceOrphanSummary(int count) {
    return '发现 $count 项异常';
  }

  @override
  String maintenanceOrphanSummarySize(String size) {
    return '可释放空间约 $size';
  }

  @override
  String get maintenanceOrphanSelectAll => '全选';

  @override
  String get maintenanceOrphanDeselectAll => '取消全选';

  @override
  String get maintenanceOrphanDeleteOne => '删除此项';

  @override
  String maintenanceOrphanSelectedHint(int count) {
    return '已选 $count 项';
  }

  @override
  String get maintenanceOrphanCleanSelected => '清理已选';

  @override
  String get maintenanceOrphanConfirmTitle => '确认清理';

  @override
  String maintenanceOrphanConfirmDeleteOne(String title) {
    return '确定清理「$title」吗？操作不可撤销。';
  }

  @override
  String maintenanceOrphanConfirmDeleteBatch(int count) {
    return '确定清理选中的 $count 项吗？操作不可撤销。';
  }

  @override
  String maintenanceOrphanCleanSuccess(int count) {
    return '已清理 $count 项';
  }

  @override
  String maintenanceOrphanCleanPartial(int ok, int fail) {
    return '成功 $ok 项,失败 $fail 项';
  }

  @override
  String get syncProgressTitle => '正在同步';

  @override
  String syncProgressCount(int applied, int total) {
    return '$applied / $total 条';
  }

  @override
  String get exchangeRatePageTitle => '汇率管理';

  @override
  String get exchangeRateEntrySubtitle => '自动获取汇率，支持手动修正';

  @override
  String get baseCurrencyLabel => '主币种';

  @override
  String get rateSourceAuto => '自动';

  @override
  String get rateSourceManual => '手动';

  @override
  String rateUpdatedAt(String date) {
    return '$date 更新';
  }

  @override
  String get rateNotFetched => '未获取';

  @override
  String get rateTapToSet => '点击手动设置';

  @override
  String get rateEditTitle => '编辑汇率';

  @override
  String rateInverseHint(String base, String rate, String quote) {
    return '反向参考:1 $base ≈ $rate $quote';
  }

  @override
  String get rateResetToAuto => '恢复自动';

  @override
  String get rateRefreshSuccess => '汇率已更新';

  @override
  String get rateRefreshFailed => '获取失败,可手动设置汇率';

  @override
  String get ratesEmptyHint => '给账户设置不同币种后,这里会出现可管理的汇率';

  @override
  String get rateDisclaimer => '数据来源:开源汇率数据,每日更新;折算仅供参考,可能与银行实际牌价有差异。';

  @override
  String convertedNetWorth(String currency) {
    return '净资产(折$currency)';
  }

  @override
  String convertedFootnote(String date) {
    return '按 $date 汇率折算,点击管理汇率';
  }

  @override
  String convertedPartialWarning(String currencies) {
    return '$currencies 未折算,点击设置汇率';
  }

  @override
  String get unconvertedBadge => '未折算';

  @override
  String get commonDetail => '详情';

  @override
  String get conversionDetailTitle => '折算详情';

  @override
  String get assetConversionToggle => '按主币种折算';

  @override
  String rateManualApplied(int count) {
    return '已应用 $count 条手动汇率';
  }

  @override
  String get netWorthTrendTitle => '净值趋势';

  @override
  String get netWorthTrend3M => '3个月';

  @override
  String get netWorthTrend6M => '6个月';

  @override
  String get netWorthTrend12M => '12个月';

  @override
  String get netWorthTrendAll => '全部';

  @override
  String get netWorthTrendLineNet => '净资产';

  @override
  String get netWorthTrendLineAssets => '总资产';

  @override
  String get netWorthTrendLineLiabilities => '总负债';

  @override
  String get netWorthFlow => '账户净收支';

  @override
  String get netWorthTransfers => '转账净影响（含费用）';

  @override
  String get netWorthAdjustments => '平账分类';

  @override
  String get netWorthFxChange => '期间流水汇兑差额';

  @override
  String get netWorthRateFallback => '无当日汇率，采用';

  @override
  String get netWorthFlowBasis => '期初、期末按当前汇率计算。流水优先按交易快照或当日汇率折算，与当前估值之差单列。仅修改余额会重算期初。';

  @override
  String get netWorthExcludedRate => '缺少汇率，未计入';

  @override
  String get netWorthTrendMultiCurrencyNote => '按当前汇率折算为主币种；缺少汇率的账户暂不计入。';

  @override
  String get txFlagExcludeFromStats => '不计入收支';

  @override
  String get txFlagExcludeFromBudget => '不计入预算';

  @override
  String get txFlagMoreOptions => '更多选项';

  @override
  String get txFlagDialogTitle => '账单标记';

  @override
  String get txFlagExcludeFromStatsHint => '不计入收支统计,但仍计入账户余额';

  @override
  String get txFlagExcludeFromBudgetHint => '不占用预算额度';

  @override
  String get txFlagExcludedTag => '不计收支';

  @override
  String get txFlagBudgetExcludedTag => '不计预算';

  @override
  String get txCurrencyLabel => '币种';

  @override
  String get txRateLabel => '汇率';

  @override
  String get transactionDoubleTapHint => '双击再记';

  @override
  String get transactionSavedNextCategory => '已保存，请选下一笔分类';

  @override
  String txConvertedPreview(Object amount, Object currency) {
    return '≈ $amount $currency';
  }

  @override
  String get txRateMissingHint => '请手动填写本笔汇率后保存';

  @override
  String get txCrossCurrencyTransferBlocked => '暂不支持跨币种转账,请分别记两笔或使用同币种账户';

  @override
  String get ledgerBaseCurrencyLabel => '主币种';

  @override
  String statsConvertedFootnote(Object currency) {
    return '含外币,已按各笔记账时汇率折算为 $currency';
  }

  @override
  String get ledgerCurrencyChangeRecalcHint => '修改本位币将按当前汇率重算全部历史交易的折算值';

  @override
  String get recalcForeignTxBanner => '检测到该账本有未折算的外币交易';

  @override
  String get recalcForeignTxAction => '按当前汇率重算折算';

  @override
  String recalcForeignTxDone(int count) {
    return '已重算 $count 笔外币交易的折算值';
  }

  @override
  String get txCurrencyPickerTitle => '选择币种';

  @override
  String recalcSyncCountHint(int count) {
    return '将重算并同步 $count 笔交易';
  }

  @override
  String get exportCsvHeaderCurrency => '币种';

  @override
  String get importFieldCurrency => '币种';

  @override
  String get currencyMOP => '澳门元';

  @override
  String get currencyMNT => '蒙古图格里克';

  @override
  String get currencyKPW => '朝鲜元';

  @override
  String get currencyKHR => '柬埔寨瑞尔';

  @override
  String get currencyLAK => '老挝基普';

  @override
  String get currencyBND => '文莱元';

  @override
  String get currencyNPR => '尼泊尔卢比';

  @override
  String get currencyBTN => '不丹努尔特鲁姆';

  @override
  String get currencyMVR => '马尔代夫拉菲亚';

  @override
  String get currencyAFN => '阿富汗尼';

  @override
  String get currencyUZS => '乌兹别克斯坦索姆';

  @override
  String get currencyTJS => '塔吉克斯坦索莫尼';

  @override
  String get currencyTMT => '土库曼斯坦马纳特';

  @override
  String get currencyKGS => '吉尔吉斯斯坦索姆';

  @override
  String get currencyQAR => '卡塔尔里亚尔';

  @override
  String get currencyKWD => '科威特第纳尔';

  @override
  String get currencyBHD => '巴林第纳尔';

  @override
  String get currencyOMR => '阿曼里亚尔';

  @override
  String get currencyJOD => '约旦第纳尔';

  @override
  String get currencyLBP => '黎巴嫩镑';

  @override
  String get currencyIQD => '伊拉克第纳尔';

  @override
  String get currencyIRR => '伊朗里亚尔';

  @override
  String get currencyYER => '也门里亚尔';

  @override
  String get currencySYP => '叙利亚镑';

  @override
  String get currencyGEL => '格鲁吉亚拉里';

  @override
  String get currencyAMD => '亚美尼亚德拉姆';

  @override
  String get currencyAZN => '阿塞拜疆马纳特';

  @override
  String get currencyRON => '罗马尼亚列伊';

  @override
  String get currencyBGN => '保加利亚列弗';

  @override
  String get currencyRSD => '塞尔维亚第纳尔';

  @override
  String get currencyISK => '冰岛克朗';

  @override
  String get currencyMDL => '摩尔多瓦列伊';

  @override
  String get currencyALL => '阿尔巴尼亚列克';

  @override
  String get currencyMKD => '北马其顿第纳尔';

  @override
  String get currencyBAM => '波黑可兑换马克';

  @override
  String get currencyGIP => '直布罗陀镑';

  @override
  String get currencyGTQ => '危地马拉格查尔';

  @override
  String get currencyHNL => '洪都拉斯伦皮拉';

  @override
  String get currencyNIO => '尼加拉瓜科多巴';

  @override
  String get currencyCRC => '哥斯达黎加科朗';

  @override
  String get currencyPAB => '巴拿马巴波亚';

  @override
  String get currencyDOP => '多米尼加比索';

  @override
  String get currencyCUP => '古巴比索';

  @override
  String get currencyJMD => '牙买加元';

  @override
  String get currencyTTD => '特立尼达和多巴哥元';

  @override
  String get currencyBSD => '巴哈马元';

  @override
  String get currencyBBD => '巴巴多斯元';

  @override
  String get currencyBZD => '伯利兹元';

  @override
  String get currencyHTG => '海地古德';

  @override
  String get currencyXCD => '东加勒比元';

  @override
  String get currencyKYD => '开曼群岛元';

  @override
  String get currencyAWG => '阿鲁巴弗罗林';

  @override
  String get currencyANG => '荷属安的列斯盾';

  @override
  String get currencyBMD => '百慕大元';

  @override
  String get currencyUYU => '乌拉圭比索';

  @override
  String get currencyPYG => '巴拉圭瓜拉尼';

  @override
  String get currencyBOB => '玻利维亚诺';

  @override
  String get currencyVES => '委内瑞拉玻利瓦尔';

  @override
  String get currencyGYD => '圭亚那元';

  @override
  String get currencySRD => '苏里南元';

  @override
  String get currencyFJD => '斐济元';

  @override
  String get currencyPGK => '巴布亚新几内亚基那';

  @override
  String get currencySBD => '所罗门群岛元';

  @override
  String get currencyTOP => '汤加潘加';

  @override
  String get currencyVUV => '瓦努阿图瓦图';

  @override
  String get currencyWST => '萨摩亚塔拉';

  @override
  String get currencyXPF => '太平洋法郎';

  @override
  String get currencyKES => '肯尼亚先令';

  @override
  String get currencyGHS => '加纳塞地';

  @override
  String get currencyMAD => '摩洛哥迪拉姆';

  @override
  String get currencyDZD => '阿尔及利亚第纳尔';

  @override
  String get currencyTND => '突尼斯第纳尔';

  @override
  String get currencyLYD => '利比亚第纳尔';

  @override
  String get currencyETB => '埃塞俄比亚比尔';

  @override
  String get currencyUGX => '乌干达先令';

  @override
  String get currencyTZS => '坦桑尼亚先令';

  @override
  String get currencyRWF => '卢旺达法郎';

  @override
  String get currencyXAF => '中非法郎';

  @override
  String get currencyXOF => '西非法郎';

  @override
  String get currencyMUR => '毛里求斯卢比';

  @override
  String get currencyBWP => '博茨瓦纳普拉';

  @override
  String get currencyNAD => '纳米比亚元';

  @override
  String get currencyZMW => '赞比亚克瓦查';

  @override
  String get currencyMWK => '马拉维克瓦查';

  @override
  String get currencyMZN => '莫桑比克梅蒂卡尔';

  @override
  String get currencyAOA => '安哥拉宽扎';

  @override
  String get currencyCDF => '刚果法郎';

  @override
  String get currencyGMD => '冈比亚达拉西';

  @override
  String get currencyGNF => '几内亚法郎';

  @override
  String get currencyLRD => '利比里亚元';

  @override
  String get currencySLE => '塞拉利昂利昂';

  @override
  String get currencySDG => '苏丹镑';

  @override
  String get currencySSP => '南苏丹镑';

  @override
  String get currencySOS => '索马里先令';

  @override
  String get currencyDJF => '吉布提法郎';

  @override
  String get currencyERN => '厄立特里亚纳克法';

  @override
  String get currencyBIF => '布隆迪法郎';

  @override
  String get currencyCVE => '佛得角埃斯库多';

  @override
  String get currencySTN => '圣多美多布拉';

  @override
  String get currencySCR => '塞舌尔卢比';

  @override
  String get currencyKMF => '科摩罗法郎';

  @override
  String get currencyLSL => '莱索托洛蒂';

  @override
  String get currencySZL => '斯威士兰里兰吉尼';

  @override
  String get currencyMGA => '马达加斯加阿里亚里';

  @override
  String get currencyMRU => '毛里塔尼亚乌吉亚';

  @override
  String get agentAssistantSettingsTitle => 'AI助手';

  @override
  String get agentAssistantSettingsSubtitle => '管理助手如何使用本地数据和工具。';

  @override
  String get agentAssistantPermissionsEntry => '权限';

  @override
  String get agentAssistantPermissionsEntryDescription => '设置修改数据的工具何时需要你的授权。';

  @override
  String get agentAssistantMemoryEntry => '本地记忆';

  @override
  String get agentAssistantMemoryEntryDescription => '查看和移除仅保存在本机的记忆。';

  @override
  String get agentAssistantActivityEntry => '最近活动';

  @override
  String get agentAssistantActivityEntryDescription => '查看本地工具调用及其结果。';

  @override
  String get agentExecutionDepthEntry => '执行深度';

  @override
  String get agentExecutionDepthEntryDescription => '更高的上限可处理更多步骤，但响应可能更慢。';

  @override
  String agentExecutionDepthSelected(int turns) {
    return '最多 $turns 个模型回合';
  }

  @override
  String get agentExecutionDepthChooseTitle => '执行深度';

  @override
  String get agentExecutionDepthQuick => '快速';

  @override
  String get agentExecutionDepthStandard => '标准';

  @override
  String get agentExecutionDepthDeep => '深入';

  @override
  String get agentExecutionDepthCustom => '自定义';

  @override
  String get agentMemoryTitle => '本地记忆';

  @override
  String get agentMemoryIntro => '这些记忆仅保存在本机，并且只会用于当前账本。';

  @override
  String get agentMemoryEmpty => '暂时没有本地记忆。';

  @override
  String get agentMemoryDeleteTitle => '删除这条记忆？';

  @override
  String get agentMemoryDeleteDescription => '删除后，AI助手将不再使用这条记忆。';

  @override
  String get agentMemoryClear => '清空当前账本记忆';

  @override
  String get agentMemoryClearTitle => '清空当前账本的全部记忆？';

  @override
  String get agentMemoryClearDescription => '这会移除当前账本的所有本地记忆，且无法撤销。';

  @override
  String get agentActivityTitle => '最近活动';

  @override
  String get agentActivityIntro => '活动记录仅保存在本机，不会参与同步。';

  @override
  String get agentActivityEmpty => '暂时没有助手活动。';

  @override
  String get agentActivityCompleted => '已完成';

  @override
  String get agentActivityFailed => '失败';

  @override
  String get agentActivityRunning => '进行中';

  @override
  String get agentActivityCancelled => '已取消';

  @override
  String get agentActivityTools => '工具';

  @override
  String get agentActivityToolCompleted => '已完成';

  @override
  String get agentActivityToolDenied => '已拒绝';

  @override
  String get agentActivityToolFailed => '失败';

  @override
  String get agentRunCancelled => '本次操作已停止。';

  @override
  String get agentRunStop => '停止';

  @override
  String get agentQueryValidationFailed => '查询参数未能纠正，暂时无法给出可靠结果。请重试。';

  @override
  String get annualReportInsightsTitle => '年度洞察';

  @override
  String get annualReportInsightsSubtitle => '从数据中发现你的消费习惯';

  @override
  String get annualReportAveragePerRecord => '平均每笔消费';

  @override
  String get annualReportAveragePerRecordDesc => '你每次记账的平均金额';

  @override
  String get annualReportDailyAverage => '日均支出';

  @override
  String get annualReportDailyAverageDesc => '平均每天花费金额';

  @override
  String get annualReportMonthlyAverage => '月均支出';

  @override
  String get annualReportMonthlyAverageDesc => '平均每月花费金额';

  @override
  String get annualReportBusiestMonth => '最活跃月份';

  @override
  String get annualReportBusiestMonthDesc => '记账活动最频繁的月份';

  @override
  String get annualReportCategoryCount => '消费分类数';

  @override
  String get annualReportCategoryCountDesc => '你使用过的消费分类数量';

  @override
  String annualReportCategoryCountValue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count个',
    );
    return '$_temp0';
  }

  @override
  String get annualReportSavingsRate => '储蓄率';

  @override
  String get annualReportSavingsRatePositive => '今年你攒下了收入的这个比例';

  @override
  String get annualReportSavingsRateNegative => '今年支出超过了收入';

  @override
  String get annualReportComparisonTitle => '收支对比';

  @override
  String get annualReportComparisonSubtitle => '每月收入与支出的对比';

  @override
  String get annualReportHighestIncome => '收入最高';

  @override
  String get annualReportHighestExpense => '支出最高';

  @override
  String get annualReportConsistency => '记账坚持';

  @override
  String annualReportDaysValue(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days天',
    );
    return '$_temp0';
  }

  @override
  String get annualReportSavingsPositive => '恭喜你攒下了';

  @override
  String get annualReportSavingsNegative => '今年花超了';

  @override
  String get annualReportMonthlyExpenseTrend => '月度支出趋势';

  @override
  String get annualReportAchieved => '已达成';

  @override
  String get annualReportNotAchieved => '未达成';

  @override
  String get annualReportDownloadHint => '扫码下载蜜蜂记账，开启你的记账之旅';

  @override
  String get attachmentKeepOriginal => '附件保存原图';

  @override
  String get attachmentKeepOriginalDesc => '原图占用更多存储空间和同步流量';

  @override
  String get transactionCopyAction => '复制为新交易';

  @override
  String get transactionCopyUnavailable => '无法复制这笔交易，请检查账本和访问权限。';

  @override
  String get aiChatGenericFailure => '抱歉,处理失败,请重试';

  @override
  String get aiChatRecordSuccessOne => '✅ 记账成功';

  @override
  String aiChatRecordSuccessMany(int count) {
    return '✅ 已记账 $count 笔';
  }

  @override
  String get agentEmptyFinalReply => '已完成。';

  @override
  String creditCardReminderDueSoonTitle(String accountName) {
    return '$accountName还款日即将到来';
  }

  @override
  String get creditCardReminderDueTodayBody => '今天是还款日，请确认本期账单已还清。';

  @override
  String creditCardReminderDueBody(int paymentDueDay) {
    return '本期还款日为$paymentDueDay日，请及时还款。';
  }

  @override
  String get reminderBackupChannelName => '记账提醒备用';

  @override
  String get reminderBackupChannelDescription => '记账提醒备用通道';

  @override
  String get autoBillingChannelName => '截图识别';

  @override
  String get autoBillingChannelDescription => '截图自动识别通知';

  @override
  String get appLinkOpenVoiceBilling => '打开语音记账';

  @override
  String get appLinkOpenImageBilling => '打开图片记账';

  @override
  String get appLinkOpenCameraBilling => '打开拍照记账';

  @override
  String get appLinkOpenAiAssistant => '打开AI小助手';

  @override
  String get appLinkOpenManualBilling => '打开手动记账';

  @override
  String get appLinkNoTargetPage => '未提供目标页面';

  @override
  String appLinkOpenPage(String page) {
    return '打开页面: $page';
  }

  @override
  String appLinkUnknownAction(String action) {
    return '未知的操作: $action';
  }

  @override
  String get appLinkNoLedger => '请先选择账本';

  @override
  String get appLinkMissingAmount => '未记账:请填写有效金额';

  @override
  String get appLinkMissingCategory => '未记账:请指定分类';

  @override
  String appLinkCategoryNotFound(String name) {
    return '未记账:分类「$name」不存在';
  }

  @override
  String get appLinkTypeIncome => '收入';

  @override
  String get appLinkTypeExpense => '支出';

  @override
  String get appLinkTypeTransfer => '转账';

  @override
  String appLinkRecorded(String type, String amount) {
    return '已记录 $type $amount 元';
  }

  @override
  String get appLinkRecordSuccess => '记账成功';

  @override
  String appLinkParamError(String message) {
    return '参数错误: $message';
  }

  @override
  String appLinkRecordFailed(String error) {
    return '记账失败: $error';
  }

  @override
  String get appLinkTextDone => '文本处理完成';

  @override
  String appLinkTextFailed(String error) {
    return '文本记账失败: $error';
  }

  @override
  String get appLinkNoText => '未提供文本内容';

  @override
  String orphanBudgetTitle(String id) {
    return '预算 #$id';
  }

  @override
  String orphanBudgetNoLedger(String type, String amount, String id) {
    return '$type · ¥$amount · 账本已删 (ledgerId=$id)';
  }

  @override
  String orphanAttachmentRowTitle(String id) {
    return '附件行 #$id';
  }

  @override
  String orphanAttachmentNoTx(String fileName, String id) {
    return '$fileName · 交易已删 (txId=$id)';
  }

  @override
  String orphanTagLinkTitle(String id) {
    return '标签关联 #$id';
  }

  @override
  String orphanTagLinkNoTx(String txId, String tagId) {
    return '交易已删 (txId=$txId, tagId=$tagId)';
  }

  @override
  String orphanTagLinkNoTag(String txId, String tagId) {
    return '标签已删 (txId=$txId, tagId=$tagId)';
  }

  @override
  String orphanTxTitle(String id) {
    return '交易 #$id';
  }

  @override
  String orphanTxNoMissing(String type, String amount, String missing) {
    return '$type · ¥$amount · $missing 已删';
  }

  @override
  String orphanTxNoCategory(String type, String amount, String id) {
    return '$type · ¥$amount · 分类已删 (categoryId=$id)';
  }

  @override
  String orphanSubcategoryTitle(String name, String id) {
    return '二级分类「$name」#$id';
  }

  @override
  String orphanSubcategoryNoParent(String kind, String id) {
    return '$kind · 父分类已删 (parentId=$id)';
  }

  @override
  String orphanBudgetNoCategory(String type, String amount, String id) {
    return '$type · ¥$amount · 分类已删 (categoryId=$id)';
  }

  @override
  String orphanSharedSubcategoryTitle(String name) {
    return '共享二级分类「$name」';
  }

  @override
  String orphanSharedSubcategoryNoParent(String id) {
    return '父分类已删 (parentSyncId=$id)';
  }

  @override
  String get orphanSharedTagOverrideTitle => '共享标签 override';

  @override
  String orphanSharedTagNoTx(String txId, String tagId) {
    return '交易已删 (txSyncId=$txId, tagSyncId=$tagId)';
  }

  @override
  String get orphanFileNoRef => '附件文件无 DB 引用';

  @override
  String get orphanCustomIconNoRef => '分类自定义图标无 DB 引用';

  @override
  String get orphanSharedIconNoRef => '共享分类图标缓存无 DB 引用';

  @override
  String orphanSyncChangeTitle(String id) {
    return '同步变更 #$id';
  }

  @override
  String orphanSyncChangeNoEntity(String entityType, String action, String id) {
    return '$entityType · $action · 实体已删 (syncId=$id)';
  }

  @override
  String get customIconFileMissing => '图片文件不存在';

  @override
  String get customIconFileTooLarge => '图片文件过大，最大支持 5MB';

  @override
  String get customIconUnsupportedFormat => '不支持的图片格式';

  @override
  String get customIconCompressFailed => '图片压缩失败';

  @override
  String customIconSaveFailed(String error) {
    return '保存图标失败: $error';
  }

  @override
  String get sharePosterAppText => 'BeeCount - 蜜蜂记账';

  @override
  String get sharePosterDefaultLedgerName => '默认账本';

  @override
  String get aiProviderNotConfiguredText => '未配置文本对话服务商';

  @override
  String aiProviderMissingTextModelFor(String name) {
    return '服务商 $name 未配置文本模型';
  }

  @override
  String get aiProviderNotConfiguredTextUsable => '未配置可用的文本对话服务商';

  @override
  String get aiProviderNotConfiguredVision => '未配置图片理解服务商';

  @override
  String get aiProviderNotConfiguredSpeech => '未配置语音转文字服务商';

  @override
  String get aiProviderNoVisionModel => '未配置视觉模型';

  @override
  String get aiProviderNoSpeechModel => '未配置语音模型';

  @override
  String get aiProviderEmptyResponse => 'API返回空响应';

  @override
  String get xlsxEmptyFile => 'Excel 文件为空或无法读取';

  @override
  String get xlsxEmptySheet => '工作表为空';

  @override
  String xlsxParseFailed(String error) {
    return '解析 Excel 文件失败: $error';
  }

  @override
  String rateFetchAllSourcesFailed(String errors) {
    return '全部源失败: $errors';
  }

  @override
  String rateFetchSourcePayloadInvalid(String source) {
    return '汇率源 $source 返回格式异常';
  }

  @override
  String donationPurchaseFailedWith(String error) {
    return '购买失败: $error';
  }

  @override
  String get donationPurchaseRequestFailed => '购买请求失败';

  @override
  String get donationUnknownError => '未知错误';

  @override
  String get donationVerificationFailed => '购买验证失败';

  @override
  String donationRestoreFailed(String error) {
    return '恢复购买失败: $error';
  }

  @override
  String get updateDownloadDone => '完成';

  @override
  String get attachmentArchiveMissing => '归档文件不存在';

  @override
  String get attachmentArchiveInvalidFormat => '归档格式错误：缺少 metadata.json';

  @override
  String get categoryPackageCompressFailed => '压缩失败';

  @override
  String get categoryPackageFileMissing => '文件不存在';

  @override
  String get categoryPackageMissingYaml => '无效的分类包：缺少 categories.yaml';

  @override
  String get categoryPackageInvalidFormat => '无效的配置文件格式';

  @override
  String get configExportInvalidYaml => '无效的YAML格式';

  @override
  String get configExportTransferCategoryMissing => '转账分类不存在';

  @override
  String configExportFileMissing(String path) {
    return '文件不存在: $path';
  }

  @override
  String ledgerTargetIdExists(String id) {
    return '目标账本ID已存在: $id';
  }

  @override
  String get ledgerMissing => '账本不存在';

  @override
  String get sharedLedgerBalanceRestricted => '共享账本成员不能修改账户余额';

  @override
  String get accountMissing => '账户不存在';

  @override
  String get syncCloudUnavailable => '云服务不可用，请检查配置或登录状态';

  @override
  String syncHealthLedgerMissing(String id) {
    return '本地找不到 ledger=$id';
  }

  @override
  String get logExportTitle => '=== BeeCount 日志导出 ===';

  @override
  String logExportTime(String time) {
    return '导出时间: $time';
  }

  @override
  String logExportCount(int count) {
    return '日志数量: $count';
  }

  @override
  String get creditCardOverpayment => '溢缴款';

  @override
  String get creditCardDebtHint => '填写当前总欠款，输入正数；没有欠款填 0。';

  @override
  String get creditCardOverpaymentHint => '填写多还后留在信用卡里的金额，输入正数。';

  @override
  String get creditCardAmountInvalid => '请输入有效金额；信用卡欠款或溢缴款请填写非负数。';

  @override
  String get creditCardReminderDueRequired => '开启提醒前，请填写还款日。';

  @override
  String get creditCardEstimateHint => '按已记流水估算，实际可用金额以银行为准。';

  @override
  String get accountAllFlows => '全部流水';

  @override
  String get accountOutflows => '支出与转出';

  @override
  String get accountInflows => '收入与转入';

  @override
  String get positiveAssetBalance => '正余额资产';

  @override
  String get negativeAssetBalanceHint => '账户负余额已从总资产扣减。';

  @override
  String get importAccountCurrencyPreview => '确认账户币种';

  @override
  String get importAccountCurrencyPreviewHint => '按币种建立或复用账户，同名多币种会拆分，旧账户不变。缺失币种时依次参考已有账户、可确定的账户币种和账本币种。当天明细相同的账单逐笔匹配，优先跳过时间最接近的一笔。';

  @override
  String get importCurrencyInvalid => '币种无效，请修正对应行：';

  @override
  String get transactionReceiptAction => '生成小票';

  @override
  String get transactionReceiptTitle => '记账小票';

  @override
  String get transactionReceiptFields => '选择小票中展示的信息';

  @override
  String get transactionReceiptLedger => '账本';

  @override
  String get transactionReceiptTags => '标签';

  @override
  String get transactionReceiptFooter => '认真记录，好好生活';

  @override
  String get transactionReceiptUnavailable => '无法生成小票，请检查这笔交易是否仍然存在。';

  @override
  String get transactionReceiptShareFailed => '分享失败，请重试。';

  @override
  String get v4RecordingMoreCategories => '更多分类';

  @override
  String get v4RecordingCategoryColumns => '快捷分类每行数量';

  @override
  String get v4RecordingCategoryColumnsFour => '4 个（默认）';

  @override
  String get v4RecordingCategoryColumnsFive => '5 个';

  @override
  String get v4RecordingCategoryColumnsScope => '在本机的收支记账页生效';

  @override
  String get v4RecordingCategorySort => '分类排序';

  @override
  String get v4RecordingCategorySortCustom => '自定义';

  @override
  String get v4RecordingCategorySortCount => '按笔数';

  @override
  String get v4RecordingCategorySortRecent => '最近使用';

  @override
  String get v4RecordingCategorySortHint => '最近使用按当前账本的账单日期排序';

  @override
  String get v4RecordingCalculationHint => '支持 + − × ÷ 四则运算';

  @override
  String v4RecordingActualAmount(String amount) {
    return '实际入账：$amount';
  }

  @override
  String get v4RecordingSaveNext => '再记一笔';

  @override
  String get v4RecordingClearAmount => '清空金额';

  @override
  String get v4RecordingSelectCategory => '请选择分类';

  @override
  String get v4RecordingSaveFailed => '保存失败，请重试';

  @override
  String get v4RecordingCategoriesFailed => '分类加载失败';

  @override
  String get v4RecordingRetry => '重试';

  @override
  String get v4RecordingDiscardTitle => '放弃本次记账？';

  @override
  String get v4RecordingDiscardMessage => '尚未保存的金额、备注和选择将被清除。';

  @override
  String get v4RateInvalid => '请输入大于 0 的有效汇率';

  @override
  String v4RecordingConvertedLabel(String currency) {
    return '折合 $currency';
  }

  @override
  String get v4CategoryToolsTitle => '分类工具';

  @override
  String get v4CategoryToolsHint => '排序、导入、分享与默认分类';

  @override
  String get v4AttachmentPending => '待保存';

  @override
  String get v4ClearSelection => '清空选择';

  @override
  String get v4HomeAllTransactions => '全部明细';

  @override
  String get v4HomeBatch => '批量';

  @override
  String get v4HomeMonthExpense => '本月支出';

  @override
  String get v4HomeMonthIncome => '本月收入';

  @override
  String get v4HomeMonthBalance => '本月结余';

  @override
  String get v4AmountsShow => '显示金额';

  @override
  String get v4AmountsHide => '隐藏金额';

  @override
  String get v4SearchTitle => '账单搜索';

  @override
  String get v4SearchRecent => '最近搜索';

  @override
  String get v4SearchClearHistory => '清除搜索历史';

  @override
  String get v4SearchInvert => '反选';

  @override
  String get v4SearchScope => '调整范围';

  @override
  String get v4SearchOriginalAmount => '原币金额';

  @override
  String get v4SearchLedgerAmount => '折算金额';

  @override
  String get v4SearchInvalidRange => '请填写有效的非负金额，并确认起止范围正确';

  @override
  String get v4SearchSetTags => '设置标签';

  @override
  String get v4SearchTagsSaved => '所选账单的标签已更新';

  @override
  String get v4SearchAll => '全部';

  @override
  String get v4SearchHint => '搜索备注、分类、金额、标签';

  @override
  String get v4SearchFilterActive => '已应用筛选';

  @override
  String v4SearchSelected(int count) {
    return '已选择 $count 笔';
  }

  @override
  String get v4DetailMonth => '本月';

  @override
  String get v4DetailYear => '本年';

  @override
  String get v4DetailCumulative => '累计';

  @override
  String get v4DetailCustom => '指定周期';

  @override
  String get v4DetailTrend => '累计金额趋势';

  @override
  String get v4DetailShare => '占比';

  @override
  String get v4DetailMissingCategory => '分类已不存在';

  @override
  String get v4DetailRecent => '近期账单';

  @override
  String get v4DetailCollapse => '收起明细';

  @override
  String v4DetailCategoryChildren(int count) {
    return '一级分类 · $count 个二级分类';
  }

  @override
  String v4DetailAmountLabel(String period, String kind) {
    return '$period$kind';
  }

  @override
  String v4DetailAllTransactions(int count) {
    return '查看全部 $count 笔';
  }

  @override
  String v4DetailRecord(String name) {
    return '记一笔 · $name';
  }

  @override
  String get minePreferences => '偏好设置';

  @override
  String get mineRecordingSettings => '记账设置';

  @override
  String get mineRecordingSettingsDesc => '工具栏、键盘与记账习惯';

  @override
  String get mineJournalSettings => '账单显示与手势';

  @override
  String get mineJournalSettingsDesc => '金额、备注、时间与滑动操作';

  @override
  String get mineCurrencySettings => '币种与汇率';

  @override
  String get mineGeneralSettings => '通用与安全';

  @override
  String get mineGeneralSettingsDesc => '语言、桌面小组件与应用锁';

  @override
  String get v4MineCloudGroup => '数据与同步';

  @override
  String get v4MineFeaturesGroup => '记账工具';

  @override
  String get v4MineHelpGroup => '应用信息';

  @override
  String get v4MineSupportGroup => '报告与分享';

  @override
  String get v4ConfigImportWarning => '导入将覆盖现有配置，建议先备份当前配置。';

  @override
  String get v4CategoryPresetIcons => '预设图标';

  @override
  String get v4CategoryCommonIcons => '常用';

  @override
  String get v4CategoryImageHint => '保留图片原色与透明背景，选择后裁剪为正方形。';

  @override
  String get welcomePreferencesLater => '这些偏好之后都可以修改。';

  @override
  String get welcomeRestoreTitle => '欢迎回来。';

  @override
  String get welcomeRestoreDescription => '恢复熟悉的账本，接着记录你的日常。';

  @override
  String get welcomeReadyDescription => '放心记下日常，数据始终由你掌控。';

  @override
  String get welcomeCloudLater => '无需现在配置。进入后可在「我的 · 云服务」中开启。';

  @override
  String get welcomeSelectBackup => '选择备份文件';

  @override
  String get welcomeRestoreContinue => '导入配置并继续';

  @override
  String get welcomeRestoreLedgersAccounts => '账本与账户';

  @override
  String get welcomeRestoreCategoriesTags => '分类与标签';

  @override
  String get welcomeRestoreSettings => '应用设置与偏好';

  @override
  String get welcomeAttachmentRestoreTitle => '把回忆也带回来。';

  @override
  String get welcomeAttachmentRestoreDescription => '先恢复附件文件。导入账单 CSV 或进行云同步后，附件会关联到对应账单。';

  @override
  String get welcomeAttachmentBackupDescription => 'TAR.GZ · 票据、截图等附件';

  @override
  String get welcomeImportAttachmentsContinue => '导入附件并完成';

  @override
  String get v4QuickAddSlideHint => '长按后滑向目标，松手进入';

  @override
  String get v4AccountDetailTitle => '账户详情';

  @override
  String get v4AmountInvalid => '请输入有效金额';

  @override
  String get v4TagCategories => '关联分类';

  @override
  String get v4TagRecord => '使用此标签记一笔';

  @override
  String get v4TagDistribution => '分类分布';

  @override
  String get v4TagOriginalLedgerTotals => '按原账本金额汇总';

  @override
  String get v4TagToolsTitle => '标签工具';

  @override
  String get v4TagToolsHint => '新增、导入、默认生成与清理';

  @override
  String get v4TrendClosing => '期末金额';

  @override
  String get v4TrendOpening => '期初金额';

  @override
  String get v4TrendChange => '期间变化';

  @override
  String get v4TrendChangeRate => '变化比例';

  @override
  String get v4DataBills => '账单数据';

  @override
  String get v4DataCategories => '分类与标签';

  @override
  String get v4DataConfiguration => '应用配置与空间';

  @override
  String get v4DataAttachments => '账单附件';

  @override
  String get v4CustomIcons => '自定义图标';

  @override
  String get v4AnalyticsTrend => '收支趋势';

  @override
  String get v4AnalyticsShowRanking => '显示分类排行';

  @override
  String get v4AnalyticsShowPie => '显示分类环图';

  @override
  String get v4AnalyticsView => '统计视角';

  @override
  String get v4AnalyticsRecalculate => '补折算';

  @override
  String get aiProviderShowKey => '显示密钥';

  @override
  String get aiProviderHideKey => '隐藏密钥';

  @override
  String get aiPromptShare => '分享提示词';

  @override
  String get aiPromptPaste => '粘贴提示词';

  @override
  String get v4AIChatSend => '发送消息';

  @override
  String get v4RecurringLastGeneratedLabel => '最近生成';

  @override
  String get v4TransactionDetailTitle => '账单详情';

  @override
  String get v4TransactionDetailSnapshot => '历史折算';

  @override
  String get v4TransactionDetailSnapshotRate => '记账时汇率';

  @override
  String v4DetailConvertedScope(String currency) {
    return '已按当前账本币种 $currency 汇总';
  }

  @override
  String v4DetailMissingConversion(int count, String currencies) {
    return '$count 笔未折算 · $currencies，暂不显示汇总金额';
  }

  @override
  String v4DetailRateDate(String date) {
    return '汇率日期 $date';
  }

  @override
  String v4DetailRatesStale(String date) {
    return '汇率已超过 7 天 · $date';
  }

  @override
  String get v4ShareCardTitle => '分享卡片';

  @override
  String get v4ShareCardProfile => '我的档案';

  @override
  String get v4InsightsCategoryShare => '分类占比';

  @override
  String get v4InsightsShareHint => '点选分类，查看它在总额中的占比';

  @override
  String get v4InsightsTapBar => '点柱形，查看对应收支';

  @override
  String get v4InsightsAverageTitle => '平均值怎么算';

  @override
  String get v4InsightsAverageDays => '按本周期截至今天已发生的天数计算，没有记账的日期也计入；不包含未来日期。';

  @override
  String get v4InsightsAverageMonths => '按本年度截至今天已发生的月份计算，没有记账的月份也计入；不包含未来月份。';

  @override
  String get v4InsightsAverageYears => '按账本记录跨越的年份计算，没有记账的年份也计入；不包含未来年份。';

  @override
  String get v4InsightsDaysUnit => '天';

  @override
  String get v4InsightsMonthsUnit => '个月';

  @override
  String get v4InsightsYearsUnit => '年';

  @override
  String get v4InsightsBalanceComposition => '收支构成';

  @override
  String get v4InsightsBalanceEquation => '结余 = 收入 − 支出';

  @override
  String get v4InsightsPreviousPeriod => '上一期';

  @override
  String get v4InsightsNextPeriod => '下一期';

  @override
  String get v4InsightsOtherCategories => '其他分类';

  @override
  String get v4InsightsSortedByAmount => '按金额排序';

  @override
  String get v4InsightsNoData => '换个统计周期，或点上方 Tab 切换收支视角。';

  @override
  String v4InsightsTrendTitle(String type) {
    return '$type趋势';
  }

  @override
  String v4InsightsAmountUnit(String currency) {
    return '单位：$currency';
  }

  @override
  String get v4InsightsCollapseCategories => '收起分类';

  @override
  String v4InsightsAllCategories(int count) {
    return '全部 $count 个分类';
  }

  @override
  String get v4AssetsAllAccounts => '全部账户';

  @override
  String get v4AssetsByCurrency => '按币种查看';

  @override
  String get v4AssetsUnifiedConversion => '统一折算';

  @override
  String get v4AssetsCurrencyView => '金额显示方式';

  @override
  String get v4AssetsHiddenIncluded => '隐藏账户仍计入净资产';

  @override
  String v4AssetsIncludesHidden(int count) {
    return '含 $count 个隐藏账户';
  }

  @override
  String get v4AssetsOrder => '资产排序';

  @override
  String get v4AssetsOrderHint => '拖动右侧把手调整分组或组内账户的顺序。';

  @override
  String get v4AssetsSeparateCurrencyHint => '分别查看各币种，不混合相加。';

  @override
  String get v4AssetsOriginal => '原币';

  @override
  String get v4AssetsDefaultExpense => '默认支出';

  @override
  String get v4AssetsDefaultIncome => '默认收入';

  @override
  String get v4AssetsTrend => '趋势';

  @override
  String get v4AssetsComposition => '构成';

  @override
  String get v4TransactionRowFieldsTitle => '完整账单字段';

  @override
  String v4TransactionRowMoreFields(int count) {
    return '更多$count项';
  }

  @override
  String get v4TransactionRowReadOnly => '只读';

  @override
  String get v4TransactionRowAccess => '访问状态';

  @override
  String get v4SharePosterProfileEyebrow => '这是我的记账日常';

  @override
  String get v4SharePosterDayCaption => '天，把生活认真记下。';

  @override
  String get v4SharePosterProfileJourney => '把记录，变成一个小习惯。';

  @override
  String get v4SharePosterOpenSourceBody => '数据由你掌握，代码向你开放。\n和社区一起，让记账保持简单。';

  @override
  String get v4SharePosterOpenSourceAction => '了解开源';

  @override
  String get v4SharePosterTopIncome => 'TOP 3 收入';

  @override
  String get v4SharePosterAverageRecords => '日均记账';

  @override
  String get v4ResourceParent => '上级';

  @override
  String get v4AccountNetWorthLabel => '计入净资产';

  @override
  String get v4AccountIncluded => '已计入';

  @override
  String get v4AccountLinkedBooks => '关联账本';

  @override
  String get v4AccountCashflow => '账户收支';

  @override
  String get v4AccountNetIncome => '收支差额';

  @override
  String get v4AccountStatsExcludeTransfers => '转账不计入收支';

  @override
  String get v4AccountBalanceRangeNote => '当前余额不随时间范围改变。';

  @override
  String get v4AccountNoTrend => '当前范围暂无历史记录';

  @override
  String get v4AccountNoPeer => '请先添加另一个同币种账户，再进行转账。';

  @override
  String get v4AccountActions => '账户操作';

  @override
  String get v4DetailAllTime => '全部时间';

  @override
  String v4AccountLedgerCount(int count) {
    return '$count 个账本';
  }

  @override
  String get appearanceCardMaterial => '皮肤卡片材质';

  @override
  String get appearanceCardMaterialDescription => '调整皮肤上卡片的透明度和磨砂。列表行共用外层卡片，底部导航保持清晰。';

  @override
  String get appearanceCardTransparency => '卡片透明度';

  @override
  String get appearanceCardOpaque => '不透明';

  @override
  String get appearanceCardTransparent => '更透明';

  @override
  String get appearanceCardBlur => '磨砂强度';

  @override
  String get appearanceCardBlurOff => '关闭';

  @override
  String get appearanceCardBlurStrong => '更强';

  @override
  String get appearanceCardMaterialReset => '恢复默认材质';

  @override
  String get appearanceCardMaterialPreview => '即时预览';

  @override
  String get appearanceCardMaterialPreviewBody => '卡片文字与图标保持清晰';

  @override
  String appearanceCardMaterialSummary(int transparency, int blur) {
    return '透明度 $transparency% · 磨砂 $blur';
  }

  @override
  String get aboutBrandStatement => '记下生活，也把数据留给自己。';

  @override
  String get aboutHelpSupport => '帮助与支持';

  @override
  String get aboutProductDetails => '了解这款产品';

  @override
  String get v4HomeBudgetAvailable => '预算可用';

  @override
  String get v4HomeUseCompactSummary => '切换为紧凑汇总';

  @override
  String get v4HomeUseStandardSummary => '切换为完整汇总';

  @override
  String get v4HomeSummaryStyle => '首页汇总样式';

  @override
  String get ledgerSetDefault => '设为默认账本';

  @override
  String get ledgerClearDefault => '取消默认账本';

  @override
  String get ledgerSetDefaultHint => '下次启动时优先打开此账本';

  @override
  String get ledgerClearDefaultHint => '下次启动时打开上次使用的账本';

  @override
  String get ledgerIconTitle => '账本图标';

  @override
  String get homeDefaultBrandIcon => '显示首页默认图标';

  @override
  String get ledgerAppearanceTitle => '账本外观';

  @override
  String get ledgerClearHint => '删除全部账单，保留账本';

  @override
  String get ledgerRemoveDeviceHint => '保留云端副本，未同步的更改会丢失';

  @override
  String get ledgerDeleteHint => '删除账本及其全部账单';

  @override
  String get ledgerDeleteCloudHint => '同时删除本机和云端的账本及账单';

  @override
  String get ledgerCoverTitle => '账本背景图';

  @override
  String get homeSwipeMonth => '上滑到下个月，下滑到上个月';

  @override
  String get homePullSearch => '下拉搜索';

  @override
  String get homeReleaseSearch => '松开搜索';

  @override
  String get homeJournalTools => '首页操作';

  @override
  String get ledgerCoverHint => '图片仅保存在本机，只用于此账本的首页汇总卡。';

  @override
  String get ledgerCoverPick => '从相册选择';

  @override
  String get ledgerCoverReset => '恢复默认';

  @override
  String get ledgerCoverReadError => '无法读取这张图片，请换一张试试。';

  @override
  String get ledgerCoverSaveError => '背景图未保存，请稍后重试。';

  @override
  String get v4HomeSummaryFull => '完整';

  @override
  String get v4HomeSummaryCompact => '精简';

  @override
  String get v4HomeSummarySliding => '滑动';

  @override
  String v4HomeSummaryStyleOption(String style) {
    return '$style汇总';
  }

  @override
  String get v4HomeSummaryFullDescription => '突出支出，显示收入、结余和预算';

  @override
  String get v4HomeSummaryCompactDescription => '预算环与支出、收入、结余同屏';

  @override
  String get v4HomeSummarySlidingDescription => '固定预算环，横滑查看收支与结余';

  @override
  String get v4HomeBudgetExceeded => '超支';

  @override
  String get recordingProgressSaving => '正在记账';

  @override
  String get recordingProgressRecognizing => '正在识别账单';

  @override
  String get recordingProgressRecognizingDetail => '整理金额、分类与备注';

  @override
  String get recordingProgressSavingDetail => '正在保存本次识别的记录';

  @override
  String get recordingProgressSlow => '这次处理时间稍长，仍在继续处理。';

  @override
  String get v4RecurringNotGeneratedYet => '尚未生成';

  @override
  String v4RecurringNextToday(String date) {
    return '下次 $date · 今天';
  }

  @override
  String v4RecurringNextTomorrow(String date) {
    return '下次 $date · 明天';
  }

  @override
  String v4RecurringNextInDays(String date, int days) {
    return '下次 $date · $days天后';
  }

  @override
  String get v4RecurringStatusPaused => '已暂停';

  @override
  String get v4RecurringStatusCompleted => '已完结';

  @override
  String get v4RecurringStatusBlocked => '等待账户恢复';

  @override
  String v4RecurringAccountHiddenWarning(String account) {
    return '关联账户「$account」已隐藏，暂停自动记账';
  }

  @override
  String v4RecurringToAccountHiddenWarning(String account) {
    return '转入账户「$account」已隐藏，暂停自动记账';
  }

  @override
  String get v4RecurringAccountMissingWarning => '关联账户不存在，请重新选择账户';

  @override
  String v4RecurringMonthlyOnDay(String freq, int day) {
    return '$freq $day 日';
  }

  @override
  String v4RecurringWithAnchor(String freq, String anchor) {
    return '$freq · $anchor';
  }

  @override
  String get v4RecurringPreviewTitle => '接下来的记账日期';

  @override
  String v4RecurringPreviewCount(int count) {
    return '接下来 $count 次';
  }

  @override
  String get v4RecurringPreviewEmptyEnded => '已超过结束日期，后续不再产生新的记账排期。';

  @override
  String get v4RecurringPreviewPausedHint => '规则已暂停，开启后恢复排期。';

  @override
  String get v4RecurringPreviewDueToday => '今天 · 保存后立即生成';

  @override
  String get v4RecurringPreviewPendingCatchUp => '待补记 · 保存后立即生成';

  @override
  String get v4RecurringPreviewTomorrow => '明天';

  @override
  String v4RecurringPreviewInDays(int days) {
    return '$days天后';
  }

  @override
  String v4RecurringPreviewMonthEndTag(String when) {
    return '$when · 月末对齐';
  }

  @override
  String v4RecurringPreviewPreservedNote(String date) {
    return '已保留上次进度（$date），修改金额或备注不会重复生成当期账单。';
  }

  @override
  String v4RecurringPreviewMonthEndNote(int day) {
    return '月末对齐：遇到天数不足的月份，自动在该月最后一天记账，次月恢复 $day 日。';
  }

  @override
  String get v4RecurringAccountHiddenBadge => '（已隐藏）';

  @override
  String get v4RecurringAmountExpense => '每次支出';

  @override
  String get v4RecurringAmountIncome => '每次收入';

  @override
  String get v4RecurringAmountTransfer => '每次转账';

  @override
  String get v4RecurringAutomatic => '自动记账';

  @override
  String v4RecurringNextCaption(String when) {
    return '下次记账 · $when';
  }

  @override
  String get v4RecurringUsageSummary => '打开或回到 App 时检查到期账单。点击卡片可设置执行方式和提醒。';

  @override
  String get fullDataExportTitle => '导出全部数据';

  @override
  String get fullDataExportSubtitle => '所有账本、图片附件和配置 · ZIP';

  @override
  String get fullDataExportDescription => '将此设备上的所有账本打包成一个 ZIP。解压后可按账本名称浏览账单 CSV 和图片附件。';

  @override
  String get fullDataExportLedgers => '所有账本与账单';

  @override
  String get fullDataExportAttachments => '图片附件';

  @override
  String get fullDataExportConfiguration => '账户、分类、标签与其他配置';

  @override
  String get fullDataExportPrivacy => 'ZIP 包含个人记账数据，请妥善保管。';

  @override
  String get fullDataExportGenerate => '生成 ZIP';

  @override
  String get fullDataExportGenerating => '正在生成 ZIP…';

  @override
  String fullDataExportReady(int ledgers, int attachments) {
    return 'ZIP 已生成 · $ledgers 个账本 · $attachments 个图片文件';
  }

  @override
  String fullDataExportMissing(int count) {
    return '$count 项文件未能加入。缺失项见 missing_files.csv。';
  }

  @override
  String get fullDataExportShare => '保存或分享 ZIP';

  @override
  String get fullDataExportAgain => '重新生成';

  @override
  String get fullDataExportError => '生成 ZIP 失败。请检查可用存储空间后重试。';

  @override
  String get fullDataExportShareError => '无法打开系统分享，请重试。';

  @override
  String get transactionMoveAction => '移到账本';

  @override
  String get transactionMoveChooseLedger => '选择目标账本';

  @override
  String get transactionMoveNoTarget => '需要另一个本位币相同的个人账本。';

  @override
  String get transactionMoveConfirmTitle => '确认移动';

  @override
  String transactionMoveConfirmMessage(int count, String source, String target) {
    return '将 $count 笔账单从「$source」移动到「$target」。';
  }

  @override
  String get transactionMoveCommit => '移动';

  @override
  String get transactionMoveWorking => '正在移动账单';

  @override
  String transactionMoveDone(int count) {
    return '已移动 $count 笔账单';
  }

  @override
  String get transactionMoveChanged => '账本或所选账单已变更，请刷新后重新选择。';

  @override
  String get transactionMoveUnsynced => '请先同步两个账本及附件，再移动账单。';

  @override
  String get transactionMovePending => '等待云端确认。联网后将继续恢复。';

  @override
  String get transactionMoveFailed => '移动账单失败，请检查连接后重试。';

  @override
  String get cloudRecurringOwner => '由 Cloud 按规则处理';

  @override
  String get cloudRecurringPausedService => 'Cloud 自动记账已停用，请检查服务器设置。';

  @override
  String get cloudRecurringPending => '本机周期账单';

  @override
  String get cloudRecurringWaiting => '等待同步';

  @override
  String get cloudRecurringReview => '核对';

  @override
  String get cloudRecurringSimilar => 'Cloud 有相似账单，请选择关联或分别保留。';

  @override
  String get cloudRecurringInvalid => '请核对关联的分类、账户和记账日期。';

  @override
  String get cloudRecurringAdopt => '交给 Cloud';

  @override
  String get cloudRecurringCreateSeparate => '创建独立的云规则';

  @override
  String get cloudRecurringLink => '选择同一笔已有规则，或创建独立的云规则。';

  @override
  String get cloudRecurringConflict => '规则已在其他设备更新或正在入账，请核对最新版本。';

  @override
  String get cloudRecurringUpgrade => '当前 Cloud 无法读取此账本的周期规则。请确认账本已同步，并将服务器升级到支持周期规则的版本。';

  @override
  String get cloudRecurringCached => '离线 · 显示上次同步的规则，Cloud 仍按已确认规则执行。';

  @override
  String get cloudRecurringDraft => '本机草稿，待提交';

  @override
  String get cloudRecurringSaveDraft => '保存草稿';

  @override
  String get cloudRecurringName => '规则名称';

  @override
  String get cloudRecurringZone => '规则时区';

  @override
  String get cloudRecurringConfirm => '确认这些记账日期后保存到 Cloud。';

  @override
  String get cloudRecurringDistinct => '确认这是另一笔独立的周期账单';

  @override
  String get cloudRecurringConflictDraft => '采用最新规则后重新编辑';

  @override
  String get cloudRecurringManualReview => '这笔本机流水有修改或附件，请先在明细中核对两笔记录，再处理重复项。';

  @override
  String get cloudRecurringDeletedHistory => '部分期次的云端流水已删除。确认后将移除这些流水的本机副本。';

  @override
  String get cloudRecurringKeepCloud => '以下期次已有流水。确认后保留已入账的一笔，移除本机尚未上传的重复副本。';

  @override
  String get cloudRecurringDraftChanges => '草稿中修改的字段';

  @override
  String get cloudRecurringWeekDay => '每周星期几';

  @override
  String get cloudRecurringYearMonth => '每年第几月';

  @override
  String get cloudRecurringSyncFirst => '请先完成账本同步再交接。';

  @override
  String get aiChatNavigation => '对话操作';

  @override
  String get aiChatNew => '新对话';

  @override
  String get aiChatHistory => '历史对话';

  @override
  String get aiChatNoHistory => '这个账本还没有历史对话。';

  @override
  String get aiChatPermissionsDepth => '权限与执行深度';

  @override
  String get aiChatClearCurrent => '清空这段对话';

  @override
  String get aiChatAnswerActions => '回答操作';

  @override
  String get aiChatCopyAnswer => '复制回答';

  @override
  String get aiChatAskAgain => '再问一次';

  @override
  String get aiChatRepeatQuery => '按相同条件重新查询';

  @override
  String aiChatCheckedCount(int count) {
    return '已查账 $count 项';
  }

  @override
  String get aiChatQueryProcess => '执行过程';

  @override
  String get aiChatWriteAccess => '记账授权';

  @override
  String get aiChatWriteQuestion => '把这笔写入账本？';

  @override
  String get aiChatConfirmWrite => '确认记账';

  @override
  String get aiChatWriteCancelled => '已取消，这笔没有记入账本。';

  @override
  String get aiChatInterrupted => '回答中断';

  @override
  String get aiChatStopped => '已停止回答';

  @override
  String get aiChatHiddenMessage => '隐私模式已隐藏消息内容';

  @override
  String get aiChatReceiptView => '查看这笔账单';

  @override
  String get aiChatReplyDetails => '展开完整回答';

  @override
  String get agentAnswerIncomeExpense => '收支结余';

  @override
  String agentAnswerMonthBalance(String month) {
    return '$month结余';
  }

  @override
  String get agentAnswerAccountBreakdown => '分账户支出';

  @override
  String get agentAnswerLowerExpense => '比上期少支出';

  @override
  String get agentAnswerHigherExpense => '比上期多支出';

  @override
  String get agentAnswerEqualExpense => '与上期支出持平';

  @override
  String get agentAnswerUnassignedAccount => '未指定账户';

  @override
  String agentAnswerTransferNote(int count) {
    return '收支已排除 $count 笔内部转账。';
  }

  @override
  String get agentAnswerFrozenBill => '回答时的账单';

  @override
  String get agentAnswerCurrentBill => '查看当前账单';

  @override
  String get agentAnswerBillChanged => '这笔账单在回答后有修改。';

  @override
  String get agentAnswerBillGone => '原账单已不在此账本，这里保留回答时的记录。';

  @override
  String get agentAnswerCurrentAmount => '当前金额';

  @override
  String get agentAnswerCurrentAccount => '当前账户';

  @override
  String get agentAnswerLegacyEvidence => '这条旧回复仅保存了查询条件，可按这些条件查看当前账单。';

  @override
  String get agentAnswerLookupCurrent => '查询当前账单';

  @override
  String get agentAnswerCurrentResults => '按原条件查到的当前账单';

  @override
  String get agentAnswerSnapshotUnavailable => '无法读取回答时保存的明细。';

  @override
  String get aiChatStartTitle => '想从哪笔账聊起？';

  @override
  String get aiChatStartExpense => '本期累计支出';

  @override
  String aiChatStartExpenseCount(int count) {
    return '$count 笔支出';
  }

  @override
  String get aiChatStartTrend => '支出走势';

  @override
  String get aiChatStartReview => '复盘这段收支';

  @override
  String aiChatStartReviewPrompt(String start, String end) {
    return '请复盘这个账本从 $start 到 $end 的收支（含首尾两天）。';
  }

  @override
  String get aiChatStartTopics => '也可以这样问';

  @override
  String get aiChatStartFood => '餐饮主要花在哪些账户？';

  @override
  String aiChatStartFoodPrompt(String start, String end) {
    return '从 $start 到 $end（含首尾两天），餐饮主要花在哪些账户？分别花了多少？';
  }

  @override
  String get aiChatStartCompare => '比上期同期多花了多少？';

  @override
  String aiChatStartComparePrompt(String start, String end) {
    return '请比较这个账本从 $start 到 $end（含首尾两天）和上个账期同期的支出。';
  }

  @override
  String get aiChatStartShopping => '这段时间购物花了多少？';

  @override
  String aiChatStartShoppingPrompt(String start, String end) {
    return '从 $start 到 $end（含首尾两天），购物一共花了多少？';
  }

  @override
  String get aiChatStartRecord => '记一笔午餐';

  @override
  String get aiChatStartRecordDraft => '记一笔午餐，金额是';

  @override
  String get aiChatStartNoBills => '从第一笔开始';

  @override
  String get aiChatStartNoBillsDetail => '这个账本还没有流水。告诉我金额和用途，确认后就能记下第一笔。';

  @override
  String get aiChatStartNoModel => '先选一个文本模型';

  @override
  String get aiChatStartNoModelDetail => '连接文本服务后，AI 助手就能理解你的问题并调用账本工具。';

  @override
  String get aiChatStartModelSettings => '打开 AI 服务设置';

  @override
  String get aiChatStartLoadError => '账本概览未能加载';

  @override
  String get aiChatStartLoading => '正在读取账本…';

  @override
  String get aiChatStartQuickActions => '快捷操作';

  @override
  String get aiChatComposerHint => '问账本，或记一笔…';

  @override
  String get aiChatRetryAnswer => '重试';

  @override
  String get aiChatPreviousPeriod => '上个月呢？';

  @override
  String get aiChatDiningAccounts => '餐饮按账户看';

  @override
  String agentAnswerSnapshotLimit(int saved, int total) {
    return '共匹配 $total 笔，已保存回答时最近 $saved 笔的明细。';
  }

  @override
  String get aiChatComposerUnconfigured => '配置文本模型后可提问';

  @override
  String get aiChatAssistantName => 'AI 助手';

  @override
  String skinCollectionCount(int count) {
    return '$count 款合集';
  }

  @override
  String skinOwnedCollectionCount(int count) {
    return '已购 · $count 款';
  }

  @override
  String skinUnlockPack(int count, String price) {
    return '解锁 $count 款 · $price';
  }

  @override
  String skinRestoreOwned(String names) {
    return '已恢复购买，可用合集为「$names」。';
  }

  @override
  String skinRestoreMissingPack(String name) {
    return '未找到「$name」的购买记录。请用购买时的 Apple 账户重新查询。';
  }

  @override
  String get skinRedeemDetails => '在 App Store 的系统面板输入赠送码，可解锁该码对应的皮肤合集。';

  @override
  String get skinPreviewExpand => '全屏试穿';

  @override
  String get skinPreviewLedger => '示例账本';

  @override
  String get skinPreviewLight => '浅色';

  @override
  String get skinPreviewDark => '深色';

  @override
  String get skinPreviewLunch => '午餐';

  @override
  String get skinPreviewMetro => '地铁';

  @override
  String get skinPreviewCoffee => '咖啡';

  @override
  String get skinPreviewIncome => '兼职收入';

  @override
  String get cloudVersionRecommendCloudTitle => '建议升级 BeeCount Cloud';

  @override
  String get cloudVersionRequireCloudTitle => '请先升级 BeeCount Cloud';

  @override
  String get cloudVersionRecommendAppTitle => '建议更新 BeeCount App';

  @override
  String get cloudVersionRequireAppTitle => '请先更新 BeeCount App';

  @override
  String get cloudVersionHomePauseCloudTitle => '云同步已暂停 · 请升级 Cloud';

  @override
  String get cloudVersionHomePauseAppTitle => '云同步已暂停 · 请更新 App';

  @override
  String cloudVersionRecommendCloudDesc(String target) {
    return '当前 Cloud 低于本版 App 推荐版本（v$target+），部分新功能或同步体验可能不可用，建议升级服务端。';
  }

  @override
  String cloudVersionRequireCloudDesc(String target) {
    return '当前 Cloud 低于最低要求（v$target+），为避免同步异常已暂停云同步。本地记账不受影响，升级服务端后点击重新检测即可恢复。';
  }

  @override
  String cloudVersionRecommendAppDesc(String target) {
    return '服务端已升级到较新版本，建议更新 App 至 v$target+ 以获得完整配套体验。';
  }

  @override
  String cloudVersionRequireAppDesc(String server, String target) {
    return '服务端 Cloud v$server 要求 App v$target+，当前已暂停云同步。本地记账不受影响，更新 App 后即可恢复。';
  }

  @override
  String cloudVersionHomeRecommendCloudDesc(String server, String target) {
    return '当前服务端为 v$server，升级至 v$target+ 可匹配新版 App。';
  }

  @override
  String cloudVersionHomePauseCloudDesc(String server, String target) {
    return '当前 Cloud v$server 低于最低要求 v$target。本地记账不受影响，升级后将自动恢复同步。';
  }

  @override
  String cloudVersionHomeRecommendAppDesc(String server, String target) {
    return '服务端已升级至 v$server，建议更新 App 至 v$target+。';
  }

  @override
  String cloudVersionHomePauseAppDesc(String server, String target) {
    return '服务端 Cloud v$server 需要 App v$target+。本地记账不受影响，更新后将自动恢复同步。';
  }

  @override
  String cloudVersionChipMinCloud(String version) {
    return '最低 Cloud v$version+';
  }

  @override
  String cloudVersionChipRecCloud(String version) {
    return '推荐 Cloud v$version+';
  }

  @override
  String cloudVersionChipMinApp(String version) {
    return '最低 App v$version+';
  }

  @override
  String cloudVersionChipRecApp(String version) {
    return '推荐 App v$version+';
  }

  @override
  String get cloudVersionRecheckAction => '重新检测';

  @override
  String get cloudVersionUpgradeGuideAction => '查看升级说明';

  @override
  String get cloudVersionGoUpdateAction => '前往更新';

  @override
  String get cloudVersionViewAction => '去查看';

  @override
  String get cloudVersionDismissAction => '知道了';

  @override
  String get cloudVersionUseOfflineAction => '先离线记账';

  @override
  String get cloudVersionBadgeRecommend => '建议升级';

  @override
  String get cloudVersionBadgeOutdated => '版本过低';

  @override
  String get cloudVersionBadgeUpdateApp => '建议更新 App';

  @override
  String get cloudVersionSyncPausedCloud => '同步已暂停 · 请升级 Cloud';

  @override
  String get cloudVersionSyncPausedApp => '同步已暂停 · 请更新 App';

  @override
  String get cloudVersionMatchedShort => '版本已匹配';

  @override
  String cloudVersionRecheckMatched(String version) {
    return '已检测到 Cloud v$version，版本已匹配';
  }

  @override
  String get cloudVersionRecheckStillMismatch => '版本仍不匹配，请完成升级后再试';

  @override
  String get cloudVersionRecheckFailed => '暂时无法连接服务端，请检查网络后重试';

  @override
  String cloudTestSuccessVersionMatched(String version) {
    return '连接成功 · BeeCount Cloud v$version（与当前 App 版本已匹配）';
  }

  @override
  String cloudTestVersionRecommendCloud(String version, String target) {
    return '连接成功（BeeCount Cloud v$version），但低于推荐版本 v$target，建议先升级服务端。仍可保存并继续使用。';
  }

  @override
  String cloudTestVersionRequireCloud(String version, String target) {
    return '已连通 BeeCount Cloud v$version，但低于本版 App 最低要求 v$target。请先升级服务端再开启同步。';
  }

  @override
  String cloudTestVersionRecommendApp(String version, String target) {
    return '连接成功（BeeCount Cloud v$version），服务端推荐搭配 App v$target+，建议稍后更新应用。';
  }

  @override
  String cloudTestVersionRequireApp(String version, String target) {
    return '已连通 BeeCount Cloud v$version，但服务端最低要求 App v$target。请先更新 App 后再同步。';
  }

  @override
  String get accountsEmptyTitle => '开始管理你的资产与负债';

  @override
  String get accountsEmptyDescription => '添加常用账户后，即可自动汇总净资产、追踪余额趋势与多币种分布。';

  @override
  String get accountsEmptyAction => '添加第一个账户';

  @override
  String get headerSkinGroupCommunity => '社区荣誉典藏';

  @override
  String get headerSkinCommunityWoodblockLamp => '青灯刻木';

  @override
  String get headerSkinCommunityHoneyJar => '松间采蜜';

  @override
  String get headerSkinCommunityStarlitHive => '星野归巢';

  @override
  String get githubCommunityTitle => 'GitHub 社区';

  @override
  String get githubRateLimitUpdateHint => 'GitHub 匿名请求已达速率上限（60 次/小时）。配置只读 GitHub Token 可提升至 5,000 次/小时。';

  @override
  String get githubConfigureTokenAction => '配置 Token';

  @override
  String get githubAboutEntrySubtitleWithUpdate => '配置只读 Token 解除更新限流，并查看社区贡献与荣誉';

  @override
  String get githubAboutEntrySubtitleCommunityOnly => '关联只读 Token 查看生态项目贡献与社区荣誉';

  @override
  String get githubAboutEntryExpired => 'Token 已失效，请重新配置';

  @override
  String get githubUpdateBoostedSubtitle => '已启用 GitHub Token 加速（5,000 次/小时）';

  @override
  String get githubTokenSetupTitle => '配置个人访问令牌 (PAT)';

  @override
  String get githubTokenExpiredTitle => 'Token 已失效';

  @override
  String get githubTokenExpiredTag => '需重新配置';

  @override
  String get githubQuotaAnonTag => '匿名 60/h';

  @override
  String get githubTokenSetupDescWithUpdate => '填写零写权限（公共仓库只读）的 GitHub Token，即可解除检查更新 403 限流，并自动统计你在 BeeCount 家族全部项目的贡献与捐赠荣誉。';

  @override
  String get githubTokenSetupDescCommunityOnly => '填写零写权限（公共仓库只读）的 GitHub Token，自动统计你在 BeeCount 家族全部项目的贡献并解锁对应社区荣誉。';

  @override
  String githubTokenExpiredDesc(String token) {
    return '当前保存的令牌 $token 已过期或被撤销，请更换新令牌或清除。';
  }

  @override
  String get githubTokenInputLabel => 'GitHub Personal Access Token';

  @override
  String get githubTokenVerifyAndSave => '验证并保存';

  @override
  String get githubTokenVerifying => '正在验证…';

  @override
  String get githubTokenVerifySuccess => 'GitHub 身份已验证并保存';

  @override
  String get githubTokenCreateAction => '去生成';

  @override
  String get githubTokenSecurityNote => '令牌仅保存于本机，无需勾选任何写权限，绝不上传云同步、导出配置或写入日志。';

  @override
  String get githubTokenInvalidError => 'Token 无效或已过期（HTTP 401/403），请检查后重试。';

  @override
  String get githubRateLimitedError => '当前 GitHub API 配额已用尽，请稍后再试。';

  @override
  String get githubNetworkError => '无法连接 GitHub，请检查网络环境后重试。';

  @override
  String get githubRefreshAction => '刷新数据';

  @override
  String get githubRefreshSuccess => '社区贡献与配额已更新';

  @override
  String get githubBenefitsTitle => '关联后可获得';

  @override
  String get githubBenefitQuotaTitle => '检查更新 API 速率配额';

  @override
  String get githubBenefitReposTitle => '生态项目贡献聚合';

  @override
  String get githubBenefitReposValue => '6 个关联仓库';

  @override
  String get githubBenefitDonationTitle => '项目捐赠支持核验';

  @override
  String get githubBenefitDonationValue => '自动匹配支持者名单';

  @override
  String get githubBenefitRewardsTitle => '社区荣誉与典藏皮肤';

  @override
  String get githubBenefitRewardsValue => '光环 · 皮肤 · 落款印';

  @override
  String get githubStarredMain => '已 Star 主仓库';

  @override
  String get githubNotStarredMain => '未 Star 主仓库';

  @override
  String get githubApiQuotaLabel => 'API 速率配额（每小时重置）';

  @override
  String get githubContributionsTitle => '生态项目贡献统计';

  @override
  String githubReposCoverage(int active, int total) {
    return '覆盖 $active / $total 个仓库';
  }

  @override
  String get githubStatCommits => 'Commits';

  @override
  String get githubStatMergedPrs => '已合并 PR';

  @override
  String get githubStatIssues => 'Issues 反馈';

  @override
  String get githubContributionsEmpty => '暂未在 BeeCount 及关联仓库中检索到代码或 Issue 记录。';

  @override
  String get githubDonationTitle => '项目捐赠支持';

  @override
  String get githubDonationVerified => '已核验';

  @override
  String get githubDonationThanks => '感谢你的慷慨支持，每一份心意都在让蜜蜂记账走得更稳更远。';

  @override
  String get githubMaintainerHonorNote => '项目维护者特权：自动享有最高级「蜂巢共创者」荣誉与全部社区典藏奖励。';

  @override
  String githubDonationNotFound(String login) {
    return '暂未在支持者名单中匹配到 @$login。';
  }

  @override
  String get githubDonationRegisterAction => '已捐赠？前往登记';

  @override
  String get githubRewardsTitle => '社区荣誉奖励';

  @override
  String githubRewardsOpenSkins(int count) {
    return '查看典藏皮肤 ($count)';
  }

  @override
  String get githubRewardHaloTitle => '「我的」页头像光环与徽章';

  @override
  String get githubRewardHaloDesc => '在个人资料卡展示专属荣誉光环与身份胶囊';

  @override
  String get githubRewardGreetingTitle => '社区致谢副标题';

  @override
  String get githubRewardGreetingDesc => '在「我的」页替换默认标语，展示同行纪念语';

  @override
  String get githubRewardPosterChopTitle => '分享海报纸面落款印';

  @override
  String get githubRewardPosterChopDesc => '在分享卡片与年度报告右下角加盖对应身份方印';

  @override
  String get githubRewardPosterChopPreview => '导出分享卡片时落款示意';

  @override
  String get githubCurrentTokenLabel => '当前令牌（仅本机）';

  @override
  String get githubUnbindAction => '解绑';

  @override
  String get githubUnbindTitle => '解除 GitHub 关联';

  @override
  String get githubUnbindMessage => '解绑后将清除本机保存的 Token，已启用的社区典藏皮肤与荣誉装饰将自动恢复默认。';

  @override
  String get githubUnbindConfirm => '确认解绑';

  @override
  String get githubUnboundToast => '已清除 GitHub Token';

  @override
  String get githubSkinLockedHintIOS => '社区共创荣誉限定';

  @override
  String get githubSkinUnlockAction => '前往社区页解锁';

  @override
  String get githubTierCoCreator => '蜂巢共创者';

  @override
  String get githubTierCoreContributor => '核心工蜂';

  @override
  String get githubTierBuilder => '筑巢者';

  @override
  String get githubTierHiveGuardian => '蜂巢守护者';

  @override
  String get githubTierGoldPatron => '黄金蜜友';

  @override
  String get githubTierSupporter => '暖心赞助者';

  @override
  String get githubTierStargazer => '社区星友';

  @override
  String githubGreetingMaintainer(String login) {
    return 'BeeCount 创建者 · @$login';
  }

  @override
  String githubGreetingCoCreator(int commits, String amount) {
    return '与蜜蜂记账共创同行 · $commits 次提交 · 已支持 ¥$amount';
  }

  @override
  String githubGreetingContributor(int commits, int prs) {
    return '感谢你的开源贡献 · $commits 次提交 · $prs 个 PR';
  }

  @override
  String githubGreetingSupporter(String tier) {
    return '感谢你的温暖支持 · $tier';
  }

  @override
  String get githubGreetingStargazer => '感谢点亮 Star · 与蜜蜂记账同行';

  @override
  String get mineProfileBindGitHub => '绑定 GitHub';

  @override
  String get mineProfileBindGitHubSubtitle => '关联开源贡献、荣誉光环与典藏皮肤';

  @override
  String get githubHonorTiersAction => '荣誉等级体系';

  @override
  String get githubHonorTiersTitle => '社区荣誉等级体系';

  @override
  String get githubHonorTiersSubtitle => '按代码贡献与项目支持双轨累计；达成后自动解锁对应头像光环、徽章、落款印与典藏皮肤。';

  @override
  String get githubHonorTierCurrentHighest => '当前 · 最高等级';

  @override
  String get githubHonorTierCurrent => '当前等级';

  @override
  String get githubHonorTierUnlocked => '已达成';

  @override
  String get githubHonorRuleBuilder => '生态 6 仓 ≥1 次 Commit 或 ≥1 个已合并 PR（不含 Issue）';

  @override
  String get githubHonorRuleCoreContributor => '≥5 个已合并 PR / ≥20 次 Commit / 跨 ≥2 个生态仓库';

  @override
  String get githubHonorRuleSupporter => '累计支持 > ¥0（匹配支持者名单）';

  @override
  String get githubHonorRuleGoldPatron => '累计支持 ≥ ¥50';

  @override
  String get githubHonorRuleHiveGuardian => '累计支持 ≥ ¥150';

  @override
  String get githubHonorRuleCoCreator => '同时达成代码贡献 + 项目支持，或项目维护者（最高荣誉）';

  @override
  String get githubHonorRewardStargazer => '星点虚线环 · 社区星友徽章';

  @override
  String get githubHonorRewardCode => '青瓷/靛青环 · 解锁「青灯刻木」皮肤 · 筑巢落款印';

  @override
  String get githubHonorRewardDonation => '琥珀金环 · 解锁「松间采蜜」皮肤 · 暖蜜落款印';

  @override
  String get githubHonorRewardCoCreator => '双层金青皇冠环 · 解锁全部 3 套典藏皮肤 · 共创朱砂落款印';

  @override
  String get v4InsightsCustomRangeTitle => '自定义时间';

  @override
  String get v4InsightsCustomPresets => '快捷区间';

  @override
  String get v4InsightsCustomDates => '起止日期';

  @override
  String get v4InsightsCustomStartDate => '开始日期';

  @override
  String get v4InsightsCustomEndDate => '结束日期';

  @override
  String get v4InsightsCustomApply => '应用';

  @override
  String get v4InsightsPresetLast7Days => '近 7 天';

  @override
  String get v4InsightsPresetLast30Days => '近 30 天';

  @override
  String get v4InsightsPresetThisQuarter => '本季度';

  @override
  String get v4InsightsPresetLastQuarter => '上季度';

  @override
  String get v4InsightsPresetLast6Months => '近半年';

  @override
  String get v4InsightsPresetLastYear => '近一年';

  @override
  String v4InsightsCustomSpanDays(int count) {
    return '共 $count 天';
  }

  @override
  String v4InsightsCustomHintDay(int count) {
    return '已选 $count 天 · 趋势图将按天展示';
  }

  @override
  String v4InsightsCustomHintMonth(int count) {
    return '已选 $count 天 · 趋势图将自动按月聚合';
  }

  @override
  String v4InsightsCustomHintYear(int count) {
    return '已选 $count 天 · 趋势图将自动按年聚合';
  }

  @override
  String get v4InsightsCustomInvalidOrder => '开始日期不能晚于结束日期';

  @override
  String get v4InsightsCustomFutureDate => '结束日期不能晚于今天';

  @override
  String get v4InsightsBucketDay => '按天';

  @override
  String get v4InsightsBucketMonth => '按月';

  @override
  String get v4InsightsBucketYear => '按年';

  @override
  String get v4InsightsAverageCustomDays => '按自定义区间内截至今天已发生的天数计算，没有记账的日期也计入；不包含未来日期。';

  @override
  String get v4InsightsCustomPosterSubtitle => '自定义区间收支总结';

  @override
  String get pollEntryTitle => '产品投票';

  @override
  String pollEntryPendingMulti(int count) {
    return '有 $count 份调研进行中 · 期待你的声音';
  }

  @override
  String get pollEntryAllCompleted => '已完成全部调研 · 可随时查看';

  @override
  String get pollBadgeOngoing => '进行中';

  @override
  String pollBadgePendingCount(int count) {
    return '$count 项待参与';
  }

  @override
  String get pollBadgePending => '待参与';

  @override
  String get pollBadgeVoted => '已参与';

  @override
  String get pollBannerAction => '去投票';

  @override
  String pollBannerMetaMulti(int count) {
    return '官方投票 · 共 $count 份进行中';
  }

  @override
  String get pollBannerMetaLongTerm => '官方投票 · 长期开放';

  @override
  String pollBannerMetaDeadline(String date) {
    return '官方投票 · $date 截止';
  }

  @override
  String pollSheetTitle(int count) {
    return '进行中的投票 ($count)';
  }

  @override
  String get pollMetaLongTerm => '长期开放';

  @override
  String pollMetaDeadline(String date) {
    return '$date 截止';
  }

  @override
  String get pollLoadFailed => '无法加载投票页，请检查网络或使用浏览器打开';

  @override
  String get creditStatementDueTitle => '本期应还';

  @override
  String creditStatementBilledRange(String range) {
    return '$range · 已出账';
  }

  @override
  String creditStatementDatesShort(String billingDate, String dueDate) {
    return '账单日 $billingDate · 还款日 $dueDate';
  }

  @override
  String creditStatementBillDateOnly(String billingDate) {
    return '账单日 $billingDate';
  }

  @override
  String creditStatementDatesMonthly(int billingDay, int dueDay) {
    return '账单日 每月$billingDay日 · 还款日 每月$dueDay日';
  }

  @override
  String creditStatementBillingDayOnly(int billingDay) {
    return '账单日 每月$billingDay日';
  }

  @override
  String creditStatementDaysLeft(int days) {
    return '剩 $days 天';
  }

  @override
  String get creditStatementDueTodayShort => '今天还款';

  @override
  String get creditStatementPaidOff => '已还清';

  @override
  String get creditStatementDetailsShort => '明细';

  @override
  String creditStatementUnbilledHint(String amount) {
    return '未出账消费 $amount（计入下期）';
  }

  @override
  String get creditStatementNoUnbilledHint => '账单日后暂无新增未出账消费';

  @override
  String get creditStatementRuleButton => '口径';

  @override
  String get creditStatementExpandBreakdown => '查看本期明细';

  @override
  String get creditStatementCollapseBreakdown => '收起本期明细';

  @override
  String get creditStatementCarryover => '上期结转';

  @override
  String get creditStatementOpeningOverpayment => '期初溢缴款';

  @override
  String get creditStatementCycleExpense => '本期消费';

  @override
  String get creditStatementCashOutSublabel => '其中含取现 / 转出';

  @override
  String get creditStatementCashOutBadge => '单独标注';

  @override
  String get creditStatementCycleRefund => '本期退款';

  @override
  String get creditStatementCycleRepayment => '周期内还款';

  @override
  String get creditStatementTotalDue => '本期应还合计';

  @override
  String get creditStatementRuleSummaryPrefix => '归属规则：';

  @override
  String get creditStatementRuleModify => '修改';

  @override
  String get creditStatementIssued => '出账金额';

  @override
  String get creditStatementPaidSince => '出账后已还';

  @override
  String get creditStatementRemaining => '预计待还';

  @override
  String get creditStatementAllocation => '核对还款归属';

  @override
  String get creditStatementAllocationHelp => '出账后转入本卡的款项默认抵扣本期，退款默认不抵扣。可修改每笔计入本期的金额，跨期或溢缴部分填 0 或扣除后填写。仅保存在本机，不修改原账单。';

  @override
  String get creditStatementActual => '实际出账';

  @override
  String get creditStatementEstimate => '流水估算';

  @override
  String get creditStatementEditActual => '填写实际出账';

  @override
  String get creditStatementResetActual => '恢复估算';

  @override
  String get creditStatementConfirmPaid => '确认已还清';

  @override
  String get creditStatementUndoPaid => '撤销还清确认';

  @override
  String get creditStatementConfirmedPaid => '已确认还清';

  @override
  String get creditStatementActualRemaining => '本期待还';

  @override
  String get creditStatementAdjustmentScope => '仅对本机本期账单生效，不修改流水或账户余额。';

  @override
  String get creditStatementAmountHelp => '请填银行出账时的总额。已归属本期的还款会自动抵扣。';

  @override
  String get creditStatementPaidHelp => '确认银行账单已结清后，本期待还将显示为 0，并停止本期提醒。不会新增还款记录。';

  @override
  String get creditStatementInvalidAmount => '请输入非负金额，最多两位小数';

  @override
  String get creditStatementApplyAmount => '计入本期';

  @override
  String get creditStatementPastDue => '已过还款日';

  @override
  String get creditStatementDisclaimer => '按账单日与已记流水估算，出账后转入本卡的款项默认计入已还，实际应还以银行为准。';

  @override
  String get creditStatementLoadFailed => '本期账单加载失败';

  @override
  String get creditStatementLoadFailedDetail => '总欠款不受影响，可重试读取本地账期统计。';

  @override
  String get creditBillingDayRuleTitle => '账单日当天消费归属';

  @override
  String get creditBillingDayRuleNextCycle => '计入下期（默认）';

  @override
  String get creditBillingDayRuleCurrentCycle => '计入本期';

  @override
  String get creditBillingDayRuleNextCycleShort => '账单日当天计入下期';

  @override
  String get creditBillingDayRuleCurrentCycleShort => '账单日当天计入本期';

  @override
  String get creditBillingDayRuleNeedDay => '请先选择账单日后再设置当天消费归属。';

  @override
  String creditBillingDayRuleNextCycleDesc(int day) {
    return '账单日（每月$day日）当天消费计入下一账期，符合多数银行规则。';
  }

  @override
  String creditBillingDayRuleCurrentCycleDesc(int day) {
    return '账单日（每月$day日）当天消费计入当期账单。';
  }

  @override
  String get creditDetailLimitAndAccount => '额度与账户';

  @override
  String get creditDetailAccountInfo => '账户信息';

  @override
  String creditDetailUsedPercent(String percent) {
    return '已用 $percent';
  }

  @override
  String get creditDetailTotalDebtNetWorth => '当前总欠款（计入净资产）';

  @override
  String get creditDetailOverpaymentNetWorth => '当前溢缴款（计入净资产）';

  @override
  String get creditDetailUnbilledNextCycle => '未出账消费（计入下期）';

  @override
  String get creditDetailUnbilledLabel => '未出账消费';

  @override
  String get creditDetailUnbilledNone => '暂无';

  @override
  String get creditDetailTotalDebtLabel => '当前总欠款';

  @override
  String get creditDetailCardNoteLabel => '卡片备注';

  @override
  String get creditDetailPaymentDueLabel => '还款日';

  @override
  String get creditDetailSetBillingDayPrompt => '设置账单日后可自动计算本期应还';

  @override
  String get creditDetailSetBillingDayAction => '去设置';

  @override
  String get creditDetailEstimateFootnote => '估算可用与本期应还均按已记流水计算，实际以银行为准。';

  @override
  String get creditDetailStatementFootnote => '按已记流水估算，实际应还以银行为准。';

  @override
  String get creditDetailStatementFallbackError => '本期账单计算失败，已回退展示总欠款';

  @override
  String creditDetailDatesCompact(int billingDay, int dueDay) {
    return '每月$billingDay日出账 · $dueDay日还款';
  }

  @override
  String creditDetailBillingDayCompact(int billingDay) {
    return '每月$billingDay日出账';
  }

  @override
  String get creditDetailRuleCurrentPill => '账单日计入本期';

  @override
  String creditDetailPaymentDayCountdown(int day, String countdown) {
    return '每月$day日 · $countdown';
  }

  @override
  String get creditCardBillingDayRequired => '请选择账单日';

  @override
  String get creditCardPaymentDueDayRequired => '请选择还款日';

  @override
  String get creditCardDaysSoftHint => '补充账单日与还款日，以启用本期账单与还款提醒';

  @override
  String get creditDetailBillingDayMissingTitle => '未设置账单日，本期账单未启用';

  @override
  String get creditDetailBillingDayMissingBody => '当前仅展示总欠款；补充账单日与还款日后，即可自动计算本期应还并开启还款提醒。';

  @override
  String get creditDetailPaymentDueMissingTitle => '未设置还款日，还款提醒未启用';

  @override
  String get creditDetailPaymentDueMissingBody => '补充还款日后，可显示还款倒计时并开启到期还款提醒。';

  @override
  String get creditListBillingDayMissingTag => '未设账单日 ›';

  @override
  String get creditListPaymentDueMissingTag => '未设还款日 ›';

  @override
  String categoryPickerUseParent(String name) {
    return '使用「$name」';
  }

  @override
  String get analyticsCategoryUnspecified => '未细分';

  @override
  String get categoryDetailBackToFamily => '查看全部';

  @override
  String get categoryDetailDirectOnlyHint => '仅一级直属交易';

  @override
  String get updateBannerAction => '去更新';

  @override
  String updateAvailablePill(String version) {
    return '新版本 $version';
  }

  @override
  String get agentRecordNotSaved => '这笔账未写入账本，请重试。';

  @override
  String get aiCloudConsentRequired => '请在 AI 设置中选择云端服务商并同意数据共享。';

  @override
  String get aiOnDeviceProvider => '本机';

  @override
  String aiOnDeviceModelSize(String size) {
    return '文本模型 · 约 $size';
  }

  @override
  String aiOnDeviceBaseSize(String size) {
    return '基础模型 · 约 $size';
  }

  @override
  String get aiOnDeviceBaseRemoveConfirm => '移除基础模型后，本机文本对话和图片理解会暂停使用。重新下载后可继续使用。';

  @override
  String get aiOnDeviceVisionTitle => '视觉扩展';

  @override
  String aiOnDeviceVisionSize(String size) {
    return '约 $size · 与基础模型配合使用';
  }

  @override
  String get aiOnDeviceVisionNeedsBase => '请先下载基础模型';

  @override
  String get aiOnDeviceVisionDownload => '下载视觉扩展';

  @override
  String get aiOnDeviceVisionTest => '测试图片理解';

  @override
  String get aiOnDeviceVisionTestPassed => '测试通过，本机模型已识别示例图片。';

  @override
  String get aiOnDeviceVisionRemove => '移除视觉扩展';

  @override
  String get aiOnDeviceVisionRemoveConfirm => '移除视觉扩展后，本机图片理解会暂停使用。重新下载后可继续使用。';

  @override
  String get aiOnDeviceVisionChooseHint => '在「能力绑定 → 图片理解」选择本机后，可离线识别照片中的账单。';

  @override
  String get aiOnDeviceVisionRecovery => '本机图片理解暂不可用。请在 AI 设置中检查基础模型和视觉扩展，或选择其他图片服务商。';

  @override
  String get aiOnDeviceInvalidImage => '无法读取这张图片，请换一张重试。';

  @override
  String aiOnDeviceSpeechSize(String size) {
    return '语音模型 · 约 $size';
  }

  @override
  String get aiOnDeviceSpeechDownload => '下载语音模型';

  @override
  String get aiOnDeviceSpeechTest => '测试语音转文字';

  @override
  String aiOnDeviceSpeechTestPassed(String transcript) {
    return '示例转写：$transcript';
  }

  @override
  String get aiOnDeviceSpeechRemove => '移除语音模型';

  @override
  String get aiOnDeviceSpeechRemoveConfirm => '移除后，本机语音转文字会暂停使用。重新下载后可继续使用。';

  @override
  String get aiOnDeviceSpeechChooseHint => '在「能力绑定 → 语音转文字」选择本机。将「文本对话」也选为本机，即可离线完成语音记账。';

  @override
  String get aiOnDeviceSpeechRecovery => '本机语音转文字暂不可用。请在 AI 设置中检查语音模型，或选择其他语音服务商。';

  @override
  String get aiOnDeviceInvalidAudio => '无法读取这段录音，请重新录制。';

  @override
  String get aiOnDevicePending => '待下载';

  @override
  String get aiOnDeviceDownloading => '正在下载模型';

  @override
  String get aiOnDevicePaused => '下载已暂停';

  @override
  String get aiOnDeviceVerifying => '正在校验模型文件';

  @override
  String get aiOnDeviceReady => '可使用';

  @override
  String get aiOnDeviceDownloadFailed => '下载中断，请检查网络后继续。';

  @override
  String get aiOnDeviceIntegrityFailed => '模型文件校验失败，请重新下载。';

  @override
  String get aiOnDeviceStorageFailed => '无法存取模型，请检查设备空间后重试。';

  @override
  String get aiOnDeviceDownload => '下载模型';

  @override
  String get aiOnDeviceResume => '继续下载';

  @override
  String get aiOnDevicePause => '暂停';

  @override
  String get aiOnDeviceRemove => '移除模型';

  @override
  String get aiOnDeviceRemoveConfirm => '移除模型会释放存储空间。若已选用本机，重新下载后可继续使用，也可以手动切换服务商。';

  @override
  String get aiOnDeviceTest => '测试模型';

  @override
  String get aiOnDeviceTestPassed => '测试通过，本机模型已完成示例工具调用。';

  @override
  String get aiOnDeviceDownloadHint => '安装模型后，文本对话可在离线时运行。';

  @override
  String get aiOnDeviceChooseHint => '在「能力绑定 → 文本对话」选择本机后，AI 助手会使用此模型。';

  @override
  String get aiOnDeviceUnsupported => '当前设备或 App 版本无法运行本机模型。';

  @override
  String get aiOnDeviceRecovery => '本机模型无法使用。请在 AI 设置中检查模型，或选择其他文本服务商。';

  @override
  String get aiOnDeviceContextTooLong => '这次对话超出本机模型的处理长度。请缩短问题或开启新对话。';

  @override
  String get aiOnDeviceTimedOut => '本机模型处理超时，请重试。';

  @override
  String get aiOnDeviceFailed => '本机模型未能完成这次请求，请重试。';

  @override
  String get aiOnDeviceSourceTitle => '下载源';

  @override
  String aiOnDeviceSourceRow(String source) {
    return '$source · 连不上时换下一个站点';
  }

  @override
  String get aiOnDeviceSourceAutomatic => '自动';

  @override
  String get aiOnDeviceSourceAutomaticHint => '优先使用上次连通的站点';

  @override
  String get aiOnDeviceSourceModelScope => '魔搭 ModelScope';

  @override
  String get aiOnDeviceSourceModelScopeHint => '国内网络可以直接连接';

  @override
  String get aiOnDeviceSourceHuggingFace => 'Hugging Face';

  @override
  String get aiOnDeviceSourceHuggingFaceHint => '模型原作者发布的站点';

  @override
  String aiOnDeviceConnectingSource(String source) {
    return '正在连接 $source…';
  }

  @override
  String aiOnDeviceDownloadSource(String source) {
    return '下载源: $source';
  }

  @override
  String get smartBillingGroupAiAndTasks => 'AI 与任务';

  @override
  String get smartBillingGroupExecution => '识别与入账';

  @override
  String get smartBillingGroupAutomation => '自动记账';

  @override
  String get smartBillingGroupPreferences => '记账偏好';

  @override
  String get smartBillingGroupGuide => '使用指南';

  @override
  String get smartBillingGuideAccordionTitle => '触发方式说明';

  @override
  String get smartBillingGuideAccordionSubtitle => '长按底部「记账」可使用拍照、相册、语音记账';

  @override
  String get smartBillingBackgroundModeTitle => '后台识别';

  @override
  String get smartBillingBackgroundModeDesc => '开启后无需等待，识别完成时通知';

  @override
  String get smartBillingReviewModeTitle => '入账前确认';

  @override
  String get smartBillingReviewModeDesc => '关闭时按各自的记账规则处理';

  @override
  String get smartBillingModeSummaryDefault => '当前生效：前台识别 · 自动入账（默认）\n识别后自动入账。如有疑似重复，整批转为待确认。等待时可点「转入后台」。';

  @override
  String get smartBillingModeSummaryBgAuto => '当前生效：后台静默执行 · 自动入账\n完成后通知。如有疑似重复，整批转为待确认。失败的任务可在任务中心重试。';

  @override
  String get smartBillingModeSummaryFgReview => '当前生效：前台识别 · 先入待确认区\n识别完成后不直接写账本，统一进入任务中心待确认区核对后一键或编辑入账。';

  @override
  String get smartBillingModeSummaryBgReview => '当前生效：后台静默执行 · 待确认区核对\n提交秒返不阻塞，后台完成后首页提醒；集中核对原图/原文后一键或编辑入账。';

  @override
  String get smartBillingNoTasks => '暂无待办';

  @override
  String smartBillingIssues(int count) {
    return '$count 项异常';
  }

  @override
  String get smartBillingPermissionMissing => '缺少权限';

  @override
  String smartBillingRecurringActiveCount(int count) {
    return '已启用 $count 项';
  }

  @override
  String smartBillingReminderDaily(String time) {
    return '每天 $time';
  }

  @override
  String get smartBillingBackgroundEnabled => '提交后即可离开，完成后通知';

  @override
  String get smartBillingReviewEnabled => '先在任务中心核对，再入账';

  @override
  String get smartBillingReviewPageRules => '页面规则的自动入账也需确认。';

  @override
  String get smartBillingAiStatusEnabled => '已启用';

  @override
  String get smartBillingAiStatusDisabled => '未启用';

  @override
  String get smartBillingAutoStatusOn => '已开启';

  @override
  String get smartBillingAutoStatusOff => '未开启';

  @override
  String get aiTaskCenterTitle => 'AI 任务中心';

  @override
  String get aiTaskCenterSubtitle => '查看后台进度、待确认账单与近 7 天记录';

  @override
  String aiTaskBadgePending(int count) {
    return '$count 笔待确认';
  }

  @override
  String aiTaskBadgeRunning(int count) {
    return '$count 项识别中';
  }

  @override
  String aiTaskBadgeFailed(int count) {
    return '$count 项未完成';
  }

  @override
  String get aiTaskBadgeHistory => '近 7 天记录';

  @override
  String get aiTaskTabPending => '待确认';

  @override
  String get aiTaskTabRunning => '进行中';

  @override
  String get aiTaskTabAnomaly => '异常';

  @override
  String get aiTaskTabDone => '已处理';

  @override
  String aiTaskHomeBannerPendingTitle(int count) {
    return '$count 笔 AI 账单待确认';
  }

  @override
  String get aiTaskHomeBannerPendingDetail => '点击核对原图、语音原文与分类后入账';

  @override
  String aiTaskHomeBannerPendingWithRunning(int runningCount) {
    return '另有 $runningCount 项正在后台识别 · 核对后入账';
  }

  @override
  String aiTaskHomeBannerRunningTitle(int count) {
    return 'AI 正在后台识别（$count）';
  }

  @override
  String aiTaskHomeBannerRunningDetail(String source) {
    return '$source · 可继续浏览或记其他账';
  }

  @override
  String aiTaskHomeBannerFailedTitle(int count) {
    return '$count 项 AI 识别未完成';
  }

  @override
  String get aiTaskHomeBannerFailedDetail => '可一键重新识别或带原图手动补记';

  @override
  String get aiTaskHomeBannerGoReview => '去确认';

  @override
  String get aiTaskHomeBannerView => '查看';

  @override
  String get aiTaskSourceImage => '相册图片';

  @override
  String get aiTaskSourceCamera => '拍照记账';

  @override
  String get aiTaskSourceVoice => '语音记账';

  @override
  String get aiTaskSourceScreenshot => '自动截图';

  @override
  String get aiTaskSourceShare => '分享图片';

  @override
  String get aiTaskSourceShortcut => '快捷指令';

  @override
  String aiTaskStageQueued(int ahead) {
    return '排队等待中（前方还有 $ahead 项）';
  }

  @override
  String get aiTaskStagePreparing => '正在准备识别数据…';

  @override
  String get aiTaskStageTranscribing => '正在将语音转为文字…';

  @override
  String get aiTaskStageInferring => 'AI 正在解析账单内容…';

  @override
  String get aiTaskStageMatching => '正在匹配分类与账户…';

  @override
  String get aiTaskRunningHintReview => '完成后将放入待确认区，可安全离开当前页';

  @override
  String get aiTaskRunningHintAuto => '可以离开当前页。完成后自动入账并通知，如有疑似重复，整批待确认。';

  @override
  String get aiTaskQueueSerialHint => '串行执行，保护本机内存稳定';

  @override
  String get aiTaskEvidenceImageTitle => '已暂存原始凭证图片';

  @override
  String get aiTaskEvidenceImageSubtitle => '点击放大核对原图 · 入账自动附为附件';

  @override
  String get aiTaskEvidenceImageNoAttach => '点击放大核对原图';

  @override
  String get aiTaskEvidenceVoiceSubtitle => '语音转写原文 · 核对后可直接入账';

  @override
  String get aiTaskEvidenceTextSubtitle => '快捷指令传入原文';

  @override
  String get aiTaskWarningFallbackCategory => '兜底分类';

  @override
  String get aiTaskWarningMissingAccount => '未匹配账户';

  @override
  String get aiTaskWarningMissingRate => '外币暂缺汇率（1:1 暂记）';

  @override
  String get aiTaskWarningPossibleDuplicate => '疑似重复账单';

  @override
  String get aiTaskWarningLedgerMissing => '目标账本已失效，请修改';

  @override
  String get aiTaskActionConfirm => '确认入账';

  @override
  String aiTaskActionConfirmSelected(int count) {
    return '确认勾选（$count笔）';
  }

  @override
  String get aiTaskActionConfirmAll => '全部确认入账';

  @override
  String get aiTaskActionEdit => '修改';

  @override
  String get aiTaskActionDiscard => '忽略';

  @override
  String get aiTaskActionDiscardGroup => '忽略整组';

  @override
  String get aiTaskActionCancel => '取消任务';

  @override
  String get aiTaskActionRetry => '重新识别';

  @override
  String get aiTaskActionManualBook => '手动补记';

  @override
  String get aiTaskActionDelete => '删除';

  @override
  String get aiTaskActionClearDone => '清空记录';

  @override
  String get aiTaskActionMoveToBackground => '转入后台';

  @override
  String get aiTaskActionViewOriginal => '看原图';

  @override
  String aiTaskBatchSummary(int count) {
    return '已选 $count 笔待确认';
  }

  @override
  String get aiTaskBatchSub => '确认后写入账本并同步';

  @override
  String get aiTaskConfirmAllDialogTitle => '全部确认入账？';

  @override
  String aiTaskConfirmAllDialogBody(int count) {
    return '将把当前 $count 笔待确认草稿写入对应账本并触发同步。';
  }

  @override
  String get aiTaskStatusFailedBadge => '识别失败';

  @override
  String get aiTaskStatusNoBillBadge => '未检测到账单';

  @override
  String get aiTaskStatusConfirmedBadge => '已确认入账';

  @override
  String get aiTaskStatusAutoBookedBadge => '自动入账';

  @override
  String get aiTaskStatusDiscardedBadge => '已忽略';

  @override
  String get aiTaskStatusCancelledBadge => '已取消';

  @override
  String get aiTaskNoBillReason => '未检测到有效支付账单（可能是非账单截图或录音不清）';

  @override
  String get aiTaskDoneRetentionHint => '本地保留 7 天，过期自动清理暂存文件';

  @override
  String get aiTaskEmptyPendingTitle => '暂无待确认账单';

  @override
  String get aiTaskEmptyPendingDescReview => '新的 AI 识别完成后会出现在这里，核对后可一键入账或进完整记账页修改。';

  @override
  String get aiTaskEmptyPendingDescAuto => '如需先核对账单，可在智能记账中开启「入账前确认」。';

  @override
  String get aiTaskEmptyRunningTitle => '当前没有进行中的识别任务';

  @override
  String get aiTaskEmptyRunningDesc => '开启「后台识别」后，图片和语音任务会在这里依次处理。';

  @override
  String get aiTaskEmptyAnomalyTitle => '暂无异常或未识别任务';

  @override
  String get aiTaskEmptyAnomalyDesc => '后台超时、失败或未识别出账单的条目会暂存于此，方便重跑或带原图补记。';

  @override
  String get aiTaskEmptyDoneTitle => '近 7 天暂无已处理记录';

  @override
  String get aiTaskEmptyDoneDesc => '已确认入账、后台自动入账及已忽略的任务会在这里保留 7 天。';

  @override
  String get aiTaskToastQueuedReview => '已转入后台识别，完成后将放入待确认区';

  @override
  String get aiTaskToastQueuedAuto => '已转入后台。如有疑似重复，整批待确认，否则自动入账并通知。';

  @override
  String aiTaskToastConfirmedCount(int count) {
    return '已确认入账 $count 笔';
  }

  @override
  String aiTaskToastConfirmedPartial(int confirmed, int skipped) {
    return '已确认 $confirmed 笔，跳过 $skipped 笔异常项';
  }

  @override
  String get aiTaskToastDiscarded => '已忽略并清理暂存文件';

  @override
  String get aiTaskToastRetried => '已重新加入后台识别队列';

  @override
  String get aiTaskToastRetryMediaMissing => '原始凭证文件已失效，请手动补记';

  @override
  String get aiTaskToastCancelled => '已取消该识别任务';

  @override
  String get aiTaskToastDoneCleared => '已清空历史记录';

  @override
  String aiTaskToastPendingReady(int count) {
    return 'AI 识别完成，有 $count 笔账单待确认';
  }

  @override
  String aiTaskToastAutoBooked(String amount) {
    return '后台自动记账成功：$amount';
  }

  @override
  String get aiTaskToastFailed => '后台识别未完成，可在任务中心重试';

  @override
  String aiTaskEditorBannerVoice(String text) {
    return '语音原文：$text';
  }

  @override
  String aiTaskEditorBannerImage(String source) {
    return '已关联$source原始凭证，保存后自动作为附件';
  }

  @override
  String aiTaskEditorBannerText(String text) {
    return '识别原文：$text';
  }

  @override
  String get aiTaskNotifyChannelName => 'AI 识别任务通知';

  @override
  String get aiTaskNotifyChannelDesc => '后台 AI 识别进度、待确认提醒与自动记账结果';

  @override
  String get aiTaskBgServiceTitle => '蜜蜂记账正在识别账单';

  @override
  String aiTaskBgServiceBody(int count) {
    return '后台队列剩余 $count 项任务，完成后将自动停止';
  }

  @override
  String aiTaskNotifyPendingTitle(int count) {
    return '$count 笔 AI 账单待确认';
  }

  @override
  String aiTaskNotifyPendingBody(String amount, String note) {
    return '金额 $amount · $note，点击进入任务中心核对';
  }

  @override
  String get aiTaskNotifyTapToReview => '点击打开 AI 任务中心核对并入账';

  @override
  String get aiTaskNotifyIosPausedTitle => '后台识别已暂存';

  @override
  String get aiTaskNotifyIosPausedBody => '受系统后台时长限制，下次打开蜜蜂记账将自动继续识别';

  @override
  String get aiTaskErrorInterrupted => '应用在识别途中被系统关闭，可点击重新识别';

  @override
  String get aiTaskErrorMediaMissing => '原始图片或录音文件已不存在';

  @override
  String get aiTaskAccountUnmatched => '未指定账户';

  @override
  String get storageAiTaskCache => 'AI 任务暂存文件';

  @override
  String storageClearAiTaskCacheMessage(String size) {
    return '将清理已完成或过期的 AI 任务暂存文件（$size），不会影响进行中或待确认的任务。';
  }

  @override
  String get accountTypeDeposit => '定期存款';

  @override
  String get loanOverpayment => '贷款溢缴';

  @override
  String get accountGroupDaily => '日常资金';

  @override
  String get accountGroupLiability => '信用与负债';

  @override
  String get accountGroupInvestment => '投资与储蓄';

  @override
  String get accountGroupFixedReceivable => '固定与应收';

  @override
  String get accountExcludeFromTotal => '不计入总资产';

  @override
  String get accountExcludeFromTotalDesc => '开启后该账户余额不计入净资产、总资产/总负债、资产构成与净值趋势，仍可正常记账和转账';

  @override
  String get accountExcludedTag => '不计入';

  @override
  String accountMoreAccountsCount(int count) {
    return '更多账户 +$count';
  }

  @override
  String get accountGroupCollapsedHint => '默认折叠';

  @override
  String get accountReconcileUpdateMarketValue => '更新市值';

  @override
  String get accountReconcileUpdateValuation => '更新估值';

  @override
  String get accountReconcileUpdateDebt => '更新欠款';

  @override
  String get accountReconcileAdjustBalance => '校准余额';

  @override
  String get accountReconcileActionRepay => '还本/转账';

  @override
  String get accountReconcileActionCollect => '收款/借出';

  @override
  String accountReconcileTargetLedger(String name) {
    return '账本: $name';
  }

  @override
  String get accountReconcileSelectLedger => '选择平账流水记入的账本';

  @override
  String accountReconcileCategoryChip(String name) {
    return '分类: $name';
  }

  @override
  String get accountReconcileExcludeStats => '不计入收支';

  @override
  String get accountReconcileExcludeBudget => '不计入预算';

  @override
  String get accountReconcileLoanInputHint => '直接输入当前剩余欠款正数，系统内部自动按负债记录。';

  @override
  String accountReconcileLoanOverpayNotice(String amount) {
    return '当前贷款账户余额已转正（$amount），将作为正资产统计，不会冲抵其他负债。';
  }

  @override
  String accountBalanceAdjustmentNote(String oldBalance, String newBalance) {
    return '平账：$oldBalance → $newBalance';
  }

  @override
  String get accountTypeSwitchAssetOnlyHint => '资产类可自由切换，禁止与负债跨向互改';

  @override
  String get accountTypeSwitchLiabilityOnlyHint => '负债类禁止直接改为资产类账户';

  @override
  String accountLegacyFlowBannerTitle(int count, String delta) {
    return '升级核对：检测到 $count 笔历史遗留流水（$delta）';
  }

  @override
  String get accountLegacyFlowBannerBody => '已开启云同步，为防止多设备重复扣减未自动改写初始基线，请一键确认：';

  @override
  String accountLegacyFlowKeepOld(String amount) {
    return '保持原估值 $amount';
  }

  @override
  String accountLegacyFlowRecalc(String amount) {
    return '按流水重算 $amount';
  }

  @override
  String get accountSharedBalanceHidden => '共享可用';

  @override
  String accountReconcileCreateDescExcludeBoth(String category) {
    return '同时新增一笔「$category」流水留痕，不计入收支与预算统计。';
  }

  @override
  String accountReconcileCreateDescExcludeStats(String category) {
    return '同时新增一笔「$category」流水，不计入收支统计，计入预算统计。';
  }

  @override
  String accountReconcileCreateDescExcludeBudget(String category) {
    return '同时新增一笔「$category」流水，计入收支统计，不计入预算统计。';
  }

  @override
  String accountReconcileCreateDescIncludeBoth(String category) {
    return '同时新增一笔「$category」流水，计入收支和预算统计。';
  }

  @override
  String get accountReconcileNoWritableLedgerHint => '当前无自有可写账本，暂仅支持「仅修改余额」；创建个人账本后可生成平账流水。';

  @override
  String get accountDetailNoOwnedLedgerHint => '当前无自有可写账本，请先创建个人账本后再记录该账户流水。';

  @override
  String get accountIncludedInNetWorth => '该账户余额计入净资产、总资产/总负债、资产构成与净值趋势';

  @override
  String get v4AssetsHiddenAllExcluded => '以下隐藏账户均不计入净资产';

  @override
  String get v4AssetsHiddenPartialIncluded => '未设为不计入的隐藏账户仍计入净资产';

  @override
  String get widgetGuideExpand => '展开步骤';

  @override
  String get widgetGuideCollapse => '收起';

  @override
  String get widgetAndroidRomTip => '小米澎湃 OS / MIUI 提示：若首页未见「蜜蜂记账」，请点击右上角「全部」→ 底部「安卓小部件」查找。';

  @override
  String get widgetCategoryAll => '全部';

  @override
  String get widgetCategoryFlow => '收支明细';

  @override
  String get widgetCategoryAsset => '资产预算';

  @override
  String get widgetCategoryHabit => '快捷与习惯';

  @override
  String get widgetHotzoneGlance => '点击左半记支出 · 右半记收入';

  @override
  String get widgetHotzoneQuickAdd => '轻点卡片直接记一笔支出';

  @override
  String get widgetHotzoneDashboard => '上方看明细 · 底部按钮记一笔';

  @override
  String get widgetHotzoneNetWorth => '轻点打开资产账户总览';

  @override
  String get widgetHotzoneBudget => '轻点打开预算管理详情';

  @override
  String get widgetHotzoneRecent => '轻点回到账单流水页';

  @override
  String get widgetHotzoneRhythm => '轻点查看统计洞察图表';

  @override
  String get widgetHotzoneBeeTrail => '轻点记一笔点亮今日蜂巢';

  @override
  String get widgetStageWallpaper => '桌面壁纸';

  @override
  String get widgetStageWhite => '纯白底';

  @override
  String widgetGridLabel(String grid) {
    return '桌面网格 $grid';
  }

  @override
  String get widgetRhythmLess => '少';

  @override
  String get widgetRhythmMore => '多';

  @override
  String get widgetBeeTrailActive => '连记中';

  @override
  String widgetRecentCount(int count) {
    return '近 $count 笔';
  }

  @override
  String widgetBudgetDaysLeft(int days) {
    return '剩 $days 天';
  }

  @override
  String get assetCompositionByType => '按类型';

  @override
  String get assetCompositionByGroup => '按分组';

  @override
  String assetCompositionOtherCount(int count) {
    return '其他 ($count项)';
  }

  @override
  String assetCompositionGroupCount(int count) {
    return '$count 大分组';
  }

  @override
  String aiTaskHomeBannerPendingWithAnomaly(int anomalyCount) {
    return '另有 $anomalyCount 项识别异常 · 点击核对';
  }

  @override
  String aiTaskBadgePendingAndAnomaly(int pendingCount, int anomalyCount) {
    return '$pendingCount 待确认 · $anomalyCount 异常';
  }

  @override
  String get aiOnDeviceTestStatusPassed => '测试通过';

  @override
  String get aiOnDeviceTestStatusFailed => '测试失败';

  @override
  String get aiOnDeviceTestInputLabel => '测试输入';

  @override
  String get aiOnDeviceTestOutputLabel => '模型输出';

  @override
  String aiOnDeviceTestExpectedHint(String expected) {
    return '预期：$expected';
  }

  @override
  String aiOnDeviceSpeechTestInput(String sample) {
    return '内置中文示例音频（$sample）';
  }

  @override
  String get aiOnDeviceVisionTestImageLabel => '224×224 纯色测试图';

  @override
  String get accountReconcileLedgerLabel => '记入账本';

  @override
  String get accountReconcileCategoryLabel => '平账分类';

  @override
  String get accountReconcileSelectCategory => '选择平账分类';

  @override
  String get recordingToolbarTitle => '自定义记账工具栏';

  @override
  String get recordingToolbarHint => '拖动调整顺序，打开开关即可常驻工具栏。隐藏的工具仍可从「更多」使用。';

  @override
  String get recordingConfirmExit => '退出记账前确认';

  @override
  String get recordingConfirmExitHint => '关闭后，返回将直接放弃未保存的修改。';

  @override
  String get recordingUseRecentAccount => '优先使用同分类上次的账户';

  @override
  String get recordingUseRecentAccountHint => '在当前账本内匹配，手动选择的账户优先。';

  @override
  String get recordingSwipeAccount => '上滑切换到下一个账户，下滑切换到上一个账户';

  @override
  String get recordingSwipeDay => '上滑到后一天，下滑到前一天';

  @override
  String get recordingHideTags => '隐藏记账标签入口';

  @override
  String get recordingMultiCurrency => '多币种记账';

  @override
  String get recordingMultiCurrencyDesc => '关闭时，新账单使用账本本位币，已有外币账单不变。';

  @override
  String get recordingKeypadHeight => '记账键盘高度';

  @override
  String get recordingKeypadHeightReset => '恢复默认';

  @override
  String get recordingOpenOnLaunch => '打开应用直接记账';

  @override
  String get recordingOpenOnLaunchDesc => '启动应用时自动进入记一笔页面';

  @override
  String get recordingOpenOnAndroidEntryDesc => '启动应用或从后台返回时，自动打开记账页';

  @override
  String get recordingRefund => '退款';

  @override
  String get recordingReimbursementReceipt => '报销到账';

  @override
  String get recordingReimbursementClose => '结清报销';

  @override
  String get recordingReimbursementReopen => '重新打开报销';

  @override
  String get recordingUnsettled => '剩余待结算';

  @override
  String get recordingTotalReceived => '累计到账';

  @override
  String get recordingExcessReceived => '超额到账';

  @override
  String get recordingDebtType => '转账用途';

  @override
  String get recordingDebtBorrow => '借入';

  @override
  String get recordingDebtLend => '借出';

  @override
  String get recordingDebtRepay => '偿还本金';

  @override
  String get repaymentLabel => '还款';

  @override
  String get markAsRepayment => '标记为还款';

  @override
  String get markAsRepaymentHint => '转入信用卡时默认勾选，可取消。';

  @override
  String get recordingDebtCollect => '收回本金';

  @override
  String get recordingDebtRemaining => '剩余本金';

  @override
  String get recordingReimbursement => '报销';

  @override
  String get reimbursementPending => '待报销';

  @override
  String get reimbursementUnpaid => '未报销';

  @override
  String get reimbursementPartial => '部分到账';

  @override
  String get reimbursementClosed => '已结清';

  @override
  String get reimbursementReceipts => '到账记录';

  @override
  String get reimbursementAdvance => '垫付';

  @override
  String get reimbursementOutstanding => '待收';

  @override
  String get reimbursementMonthReceived => '本月到账';

  @override
  String get reimbursementBatchUnavailable => '请先升级云端服务再使用批量报销';

  @override
  String get reimbursementBatchDue => '不含本笔时待收';

  @override
  String get reimbursementBatchEdit => '批量修改';

  @override
  String get reimbursementBatchKeepAccounts => '保留各笔原账户';

  @override
  String get reimbursementBatchKeepTimes => '保留各笔原时间';

  @override
  String get reimbursementBatchInferred => '这些旧记录按账户和到账时间合并。请核对每笔账单后再保存。';

  @override
  String get reimbursementBatchEditTitle => '修改报销到账';

  @override
  String get reimbursementBatchEntry => '批量报销';

  @override
  String get reimbursementBatchHint => '请选择同币种的垫付账单';

  @override
  String get reimbursementBatchAccount => '到账账户';

  @override
  String get reimbursementBatchTime => '到账时间';

  @override
  String get reimbursementBatchConfirm => '确认到账';

  @override
  String get reimbursementBatchAmount => '本次到账';

  @override
  String get reimbursementBatchList => '报销清单';

  @override
  String reimbursementBatchTitle(int count) {
    return '报销到账（$count 笔）';
  }

  @override
  String get settlementRefundRecord => '退款记录';

  @override
  String get settlementReimbursementRecord => '报销记录';

  @override
  String get settlementOriginal => '原账单';

  @override
  String get settlementMissingOrigin => '原账单不可用';

  @override
  String get settlementFullyRefunded => '已全额退款';

  @override
  String get settlementRefunded => '已退';

  @override
  String get reimbursementOrigin => '原垫付账单';

  @override
  String get reimbursementNoResults => '没有符合条件的报销记录';

  @override
  String get recordingTransferFee => '手续费';

  @override
  String get recordingDiscount => '优惠';

  @override
  String get recordingFeeDeducted => '从转账金额中扣除';

  @override
  String get recordingClearAdjustment => '清除';

  @override
  String get recordingInvalidAdjustment => '请检查金额、手续费与优惠';

  @override
  String get transactionGesturesTitle => '账目手势';

  @override
  String get transactionGesturesSubtitle => '设置点击操作、左右滑动和上下切换的距离';

  @override
  String get swipeDistancesTitle => '滑动触发距离';

  @override
  String get swipeDistanceShort => '账单短滑';

  @override
  String get swipeDistanceLong => '账单长滑';

  @override
  String get swipeDistanceVertical => '日期和账户上下滑';

  @override
  String get swipeDistancesReset => '恢复默认';

  @override
  String get transactionGestureTap => '点击';

  @override
  String get transactionGestureSwipeLeft => '左长滑';

  @override
  String get transactionGestureSwipeRight => '右长滑';

  @override
  String get transactionGestureDefault => '页面默认';

  @override
  String get transactionGestureNone => '无操作';

  @override
  String get transactionGestureShortSwipeLeft => '左短滑';

  @override
  String get transactionGestureShortSwipeRight => '右短滑';

  @override
  String get transactionGestureExpenseOnly => '仅对支出生效';

  @override
  String get transactionGesturesHelp => '短滑、长滑可分别设置，松手时执行对应操作。删除后可在原位撤销，撤销时间为 5 秒。';

  @override
  String get accountGroupsTitle => '账户分组';

  @override
  String get accountGroupByType => '按类型归组';

  @override
  String get accountGroupSaveFailed => '账户已保存，但分组未能更新。请在编辑账户时重新选择分组。';

  @override
  String get accountGroupsCustom => '自定义分组';

  @override
  String get accountGroupsDefault => '默认分组';

  @override
  String get accountGroupsNew => '新建分组';

  @override
  String get accountGroupsEdit => '编辑分组';

  @override
  String get accountGroupsName => '分组名称';

  @override
  String get accountGroupsIcon => '分组图标';

  @override
  String get accountGroupsMembers => '选择账户';

  @override
  String get accountGroupsHint => '勾选后移入此组。取消勾选后回到默认分组，若该组已删除则转入「未分组」。';

  @override
  String get accountGroupsDefaultHint => '点按分组可更换图标。删除默认分组后，组内账户移到「未分组」。';

  @override
  String get accountGroupsRemove => '删除分组';

  @override
  String get accountGroupsRemoveHint => '组内账户将回到各自的默认分组，若默认分组已删除则转入「未分组」。余额和流水都会保留。';

  @override
  String get accountGroupsDuplicate => '分组名称已存在';

  @override
  String get accountGroupsInvalid => '请输入 1 至 32 个字符';

  @override
  String get accountGroupsLimit => '最多可建 100 个分组';

  @override
  String get accountGroupsNoId => '缺少账户标识，暂时无法分组或排序';

  @override
  String get accountGroupsConflict => '云端分组已更新，本机还有未上传的更改。请选择要保留的版本。';

  @override
  String get accountGroupsUseLocal => '保留本机并上传';

  @override
  String get accountGroupsUseCloud => '使用云端分组';

  @override
  String get accountGroupsPending => '已在本机保存，等待同步';

  @override
  String get accountGroupsStale => '分组已经更新，请重新编辑。';

  @override
  String get accountGroupsFailed => '操作未完成，请重试。';

  @override
  String get v4AssetsGroupOrder => '分组排序';

  @override
  String get v4AssetsAccountOrder => '组内排序';

  @override
  String get accountGroupsUngrouped => '未分组';

  @override
  String accountGroupsRemoveDefault(String name) {
    return '删除「$name」？';
  }

  @override
  String get accountGroupsRemoveDefaultHint => '组内账户会移到「未分组」。自定义分组、账户余额和流水不变。之后可以恢复此分组。';

  @override
  String get accountGroupsRestoreDefaults => '恢复默认分组';

  @override
  String get accountGroupsRestoreHint => '选择要恢复的分组。对应的未分组账户将自动归回。';

  @override
  String get batchTagAppend => '追加';

  @override
  String get batchTagReplace => '替换';

  @override
  String get batchTagRemoving => '将移除以下原有标签';

  @override
  String get batchTagChoose => '请选择要添加或移除的标签';

  @override
  String get searchViews => '常用筛选';

  @override
  String get searchViewName => '筛选名称';

  @override
  String get searchMissingAttachment => '未附票据';

  @override
  String get searchRollingPeriod => '跟随当前账期';

  @override
  String get searchSavedViewMissing => '筛选关联的分类、账户或标签已失效';

  @override
  String get recordingLockBatch => '连续记账固定项';

  @override
  String get recordingPinned => '已固定';

  @override
  String get recordingPinCombination => '固定分类和账户';

  @override
  String get recordingPairLimit => '最多固定三个组合，请先移除一个。';

  @override
  String get recordingPairSelect => '请先选择分类和账户';

  @override
  String get recordingLockHint => '本轮再记时沿用，退出或切换账本自动清除。';

  @override
  String get gestureTry => '试一试手势';

  @override
  String get gestureSample => '测试账单，不会修改数据';

  @override
  String get journalCompactList => '紧凑核对模式';

  @override
  String get recordingKeepLinkedKind => '为保留拆分、报销或关联流水，请保留当前收支类型。';

  @override
  String get settlementActualExpense => '实际支出';

  @override
  String get settlementRefundable => '剩余可退';

  @override
  String get settlementViewOriginal => '查看原单';

  @override
  String get reimbursementTrack => '报销跟进';

  @override
  String get reimbursementProject => '报销项目';

  @override
  String get reimbursementParty => '经办方';

  @override
  String get reimbursementSubmitted => '已提交';

  @override
  String get reimbursementUnsubmitted => '未提交';

  @override
  String get reimbursementOverdue => '逾期';

  @override
  String get reimbursementSubmitDate => '提交日';

  @override
  String get reimbursementExpectedDate => '预计到账日';

  @override
  String get reimbursementPersonal => '差额转为个人承担';

  @override
  String get reimbursementWaiting => '等待天数';

  @override
  String get reimbursementTrackingHint => '跟进信息仅保存在本机，未附票据按缺少附件统计。';

  @override
  String get reimbursementNoProject => '未分项目';

  @override
  String get aiCompareExisting => '已记账单';

  @override
  String get aiCompareDraft => '本次识别';

  @override
  String get aiKeepBoth => '保留两笔';

  @override
  String get aiOnlyAttach => '仅补附件';

  @override
  String get aiIgnoreDuplicate => '忽略此笔';

  @override
  String get aiCompareDuplicate => '核对疑似重复';

  @override
  String get aiSameBatch => '同批待确认';

  @override
  String get pageProbeTitle => '页面元素探测';

  @override
  String get pageProbeSubtitle => '测试微信和支付宝的支付成功页、账单详情页';

  @override
  String get pageProbeDisabled => '探测未开启';

  @override
  String get pageProbeReady => '无障碍服务已连接';

  @override
  String get pageProbeDisconnected => '无障碍服务尚未连接，请刷新或检查设置';

  @override
  String get pageProbeInfo => '仅在你点击磁贴或倒计时结束时探测一次。不会截图、上传或记账。';

  @override
  String get pageProbeEnable => '开启页面探测';

  @override
  String get pageProbeConsentTitle => '允许使用无障碍服务？';

  @override
  String get pageProbeConsentBody => '此服务有读取屏幕内容的能力。你主动触发后，蜜蜂记账只检查微信或支付宝当前页面的文字、控件描述与结构，判断金额、商户、时间、付款方式和单号等字段能否读取。请只在支付成功页或账单详情页使用。\n\n不会操作其他应用、截图、记账或上传。最近 20 份脱敏报告保存在本机，包含应用版本、探测时间、字段类型和节点统计，不含页面原文。你可以复制报告、清空记录或随时撤回同意。';

  @override
  String get pageProbeAgree => '同意并前往设置';

  @override
  String get pageProbeSettings => '在系统无障碍设置中开启「蜜蜂记账 · 页面探测」，然后返回。';

  @override
  String get pageProbeRevoke => '撤回同意';

  @override
  String get pageProbeRevokeMessage => '将停止探测、关闭服务并清空本机报告。已复制到剪贴板的内容不受影响。';

  @override
  String get pageProbeFailed => '操作未完成，请刷新后重试。';

  @override
  String get pageProbeUnavailable => '无法连接探测工具，请确认已安装探测版。';

  @override
  String get pageProbeRefresh => '刷新状态';

  @override
  String get pageProbeTile => '快捷设置磁贴';

  @override
  String get pageProbeTileHelp => '下拉并编辑快捷设置，添加「页面探测」。停在目标页面，下拉点磁贴后立即收起面板，稍等片刻再回来查看报告。';

  @override
  String get pageProbeTileAdd => '添加磁贴';

  @override
  String get pageProbeTileManual => '请下拉编辑快捷设置，手动添加「页面探测」。';

  @override
  String get pageProbeTimer => '倒计时探测';

  @override
  String get pageProbeTimerHelp => '先打开目标页面，再回来启动倒计时。结束前切回微信或支付宝，保持目标页面可见。';

  @override
  String pageProbeSeconds(int seconds) {
    return '$seconds 秒';
  }

  @override
  String get pageProbeStart => '开始单次探测';

  @override
  String pageProbeCountdown(int seconds) {
    return '还剩 $seconds 秒，请切回目标页面';
  }

  @override
  String get pageProbeHistory => '探测报告';

  @override
  String get pageProbeEmpty => '暂无报告。请分别测试微信和支付宝的支付成功页、账单详情页。';

  @override
  String get pageProbeHistoryHelp => '仅保留最近 20 份。展开报告标注实际页面，便于对照探测结果。';

  @override
  String get pageProbeCopyAll => '复制全部报告';

  @override
  String get pageProbeCopy => '复制脱敏报告';

  @override
  String get pageProbeClear => '清空本机的全部探测报告？';

  @override
  String get pageProbeUnknown => '未识别';

  @override
  String get pageProbeUnlabeled => '未标注';

  @override
  String get pageProbeSuccessPage => '支付成功页';

  @override
  String get pageProbeDetailPage => '账单详情页';

  @override
  String get pageProbeActual => '实际页面';

  @override
  String get pageProbeGuess => '推测页面';

  @override
  String get pageProbeTimedOut => '未等到目标页面，请收起快捷面板后重试。';

  @override
  String get pageProbeUnsupported => '未找到微信或支付宝的活动页面。';

  @override
  String get pageProbeLocked => '设备已锁定，已跳过。';

  @override
  String get pageProbeBlocked => '为保护隐私，已跳过此页面。';

  @override
  String get pageProbeUnreadable => '未读到文字或控件描述，页面可能受保护。';

  @override
  String pageProbeReadable(int readable, int total) {
    return '可读节点 $readable / $total';
  }

  @override
  String pageProbeIdCount(int count) {
    return '带控件 ID 的节点 $count 个';
  }

  @override
  String get pageProbeMerged => '合并文本';

  @override
  String get pageProbeTruncated => '已达采集上限，结果可能不完整。';

  @override
  String get pageProbeCandidates => '字段候选数量仅供判断可读性，不代表内容正确。';

  @override
  String get pageProbePaymentStatus => '支付状态';

  @override
  String get pageProbePaid => '实付金额';

  @override
  String get pageProbeAmount => '其他金额';

  @override
  String get pageProbeDiscount => '优惠';

  @override
  String get pageProbeBalance => '余额';

  @override
  String get pageProbeOriginal => '原价';

  @override
  String get pageProbeChannel => '付款方式';

  @override
  String get pageProbeMerchant => '商户';

  @override
  String get pageProbeTime => '交易时间';

  @override
  String get pageProbeOrder => '完整单号';

  @override
  String get pageProbeMaskedOrder => '掩码单号';

  @override
  String get pageRulesTitle => '页面规则记账';

  @override
  String get pageRulesSubtitle => '添加支付页面，设置字段和入账方式';

  @override
  String get pageRuleReviewWarning => '请核对金额、付款方式和时间';

  @override
  String get pageRuleTimeWarning => '交易时间未核实';

  @override
  String get pageRuleUndo => '撤销入账';

  @override
  String get pageRuleUndoFailed => '账单已修改或不可撤销，请查看详情';

  @override
  String get pageRuleUndoQuestion => '撤销这笔自动记账？这笔账单将从账本中移除。';

  @override
  String get pageRulesEnable => '启用页面规则记账';

  @override
  String get pageRulesOff => '规则已暂停，已保存的设置会保留。';

  @override
  String get pageRulesOn => '仅检查已开启规则对应的应用。';

  @override
  String get pageRulesDefault => '默认处理方式';

  @override
  String get pageRulesNotify => '通知确认';

  @override
  String get pageRulesNotifyHint => '收到通知后可确认、编辑或忽略。划走通知仍保留待确认账单。';

  @override
  String get pageRulesSilent => '静默待确认';

  @override
  String get pageRulesSilentHint => '不发送通知，稍后在任务中心核对。';

  @override
  String get pageRulesPopup => '弹窗确认';

  @override
  String get pageRulesPopupHint => '在支付结束后显示记账卡片。关闭卡片后可稍后核对。';

  @override
  String get pageRulesAuto => '自动记账';

  @override
  String get pageRulesAutoHint => '只自动记录信息完整、账户匹配且未重复的新付款。其他账单需核对。';

  @override
  String get pageRulesInherit => '跟随全局设置';

  @override
  String get pageRulesBookedNotify => '自动记账成功通知';

  @override
  String get pageRulesPrivate => '锁屏隐藏金额及商户';

  @override
  String get pageRulesNotifications => '开启通知';

  @override
  String get pageRulesNoNotifications => '通知未开启。收不到提醒时，请到任务中心核对。';

  @override
  String get pageRulesPrefs => '记账偏好';

  @override
  String get pageRulesList => '页面规则';

  @override
  String get pageRulesAdd => '添加页面规则';

  @override
  String get pageRulesEdit => '编辑页面规则';

  @override
  String get pageRulesName => '规则名称';

  @override
  String get pageRulesActive => '启用这条规则';

  @override
  String get pageRulesEmpty => '先添加一张微信或支付宝回单，选择实付金额、商户等字段。';

  @override
  String get pageRulesDelete => '删除规则';

  @override
  String get pageRulesDeleteHint => '删除后将停止识别此页面，已有账单和待确认记录会保留。';

  @override
  String get pageRulesHistory => '页面记账记录';

  @override
  String get pageRulesHistoryHint => '核对待确认账单、查看记录或撤销自动入账';

  @override
  String get pageRulesNoHistory => '还没有页面记账记录。';

  @override
  String get pageRulesReview => '待确认与历史';

  @override
  String get pageRulesTaskCenter => '记账任务中心';

  @override
  String get pageRulesUndone => '已撤销';

  @override
  String get pageRulesIgnored => '已忽略';

  @override
  String get pageRulesConfirm => '确认记账';

  @override
  String get pageRulesIgnore => '忽略';

  @override
  String get pageRulesSource => '目标页面';

  @override
  String get pageRulesCapture => '采集页面样本';

  @override
  String get pageRulesCaptureHint => '打开一张回单，再回来开始倒计时。结束前切回回单，稍等后返回此页。采集时不会记账。';

  @override
  String get pageRulesCaptureFailed => '未采集到匹配的回单，请核对应用和页面后重试。';

  @override
  String get pageRulesBindings => '字段对应关系';

  @override
  String get pageRulesBindingsHint => '点按字段选择页面元素。显示的样本只用于预览，每次记账都会读取新值。';

  @override
  String get pageRulesPreview => '试算预览';

  @override
  String get pageRulesDestination => '记入账本';

  @override
  String get pageRulesAction => '处理方式';

  @override
  String get pageRulesUnbound => '不读取';

  @override
  String get pageRulesChoose => '请选择';

  @override
  String get pageRulesNoOptions => '没有可用选项，请先在应用中添加。';

  @override
  String get pageRulesCheckAgain => '换一张回单复测';

  @override
  String get pageRulesGlobalReview => '智能记账已开启「入账前确认」，自动入账将改为待确认。';

  @override
  String get pageRulesInvalid => '请先采集页面并检查必填字段、账本和分类。';

  @override
  String get pageRulesChanged => '账本或规则已变化，请刷新后重试。';

  @override
  String get pageRulesDetailsHint => '详情页只供核对。全局自动记账在此页使用通知确认，旧回单不会新增支出。';

  @override
  String get pageRulesTile => '页面记账';

  @override
  String get pageRulesConsent => '允许页面规则读取支付回单？';

  @override
  String get pageRulesDisclosure => '无障碍服务有读取屏幕内容的能力。采集样本和运行已启用的规则时，蜜蜂记账会在本机检查微信或支付宝当前页面的文字、描述和结构，不截图或模拟点击。\n\n样本仅在内存中保留 5 分钟。规则会保存所选字段定位、付款方式和账户映射，使用交易标识摘要去重。匹配结果按设置生成草稿或写入账本，正式账单遵循账本的同步设置。可随时暂停或撤回同意。';

  @override
  String get pageRulesPermission => '启用无障碍服务';

  @override
  String get pageRulesPermissionHint => '在系统无障碍设置中开启蜜蜂记账的服务，然后返回此页。';

  @override
  String get pageRulesRevoke => '撤回规则授权';

  @override
  String get pageRulesRevokeMessage => '将停用并删除所有页面规则，已有账单和待确认记录会保留。';

  @override
  String get pageRulesTileHint => '也可以在下拉面板添加「页面记账」磁贴，录制时点击并立即收起面板。';

  @override
  String get pageRulesArmTile => '用磁贴采集';

  @override
  String get pageRulesWaiting => '请在 2 分钟内打开回单并点按「页面记账」磁贴。';

  @override
  String get pageRulesWaitingTimer => '请切回回单，采集完成后再返回。';

  @override
  String get pageRulesMissing => '需要重新选择';

  @override
  String get pageRulesBound => '已绑定，采集后可调整';

  @override
  String get pageRulesNoCandidate => '没有可用元素';

  @override
  String get pageRulesKeyword => '仅匹配商户关键词（可选）';

  @override
  String get pageRulesNotVerified => '需要复测';

  @override
  String get pageRulesVerified => '复测通过';

  @override
  String get pageRulesVerifyHint => '请再采集一笔不同的付款，使用相同页面和付款方式。两笔都通过校验后才可自动入账。';

  @override
  String get pageRulesSameSample => '这是同一笔付款，请换一张回单。';

  @override
  String get pageRulesAccountHint => '请把样本中的付款方式对应到账户。付款方式变化时需手动核对。';

  @override
  String get pageRulesNoAccount => '不关联账户，保留待确认';

  @override
  String get pageRulesReviewOnly => '当前条件仅支持待确认';

  @override
  String get pageRulesAutoBlocked => '未复测的规则仍会保留待确认。';

  @override
  String get pageRulesWaitingEnable => '规则已保存。请开启页面规则记账后使用。';

  @override
  String get pageRulesConflict => '多条规则或账单信息冲突，请核对。';

  @override
  String get pageRulesAmbiguous => '匹配结果不唯一，请重新标记元素。';

  @override
  String get pageRulesStructure => '页面结构已变化，请重新采集。';

  @override
  String get pageRulesCurrency => '当前只支持人民币回单和账本。';

  @override
  String get pageRulesAmountIssue => '未找到唯一实付金额，请重新选择。';

  @override
  String get pageRulesIssue => '最近一次提醒';

  @override
  String get pageRulesNoMatch => '样本与规则不匹配，请检查字段和商户关键词。';

  @override
  String get pageRulesLedgerEmpty => '请先创建人民币账本，并添加支出分类。';

  @override
  String get pageRulesDiscard => '放弃本次修改？';

  @override
  String get pageRulesDiscardHint => '尚未保存的规则修改和回单样本将清除。';

  @override
  String get pageRulesResult => '已记账';

  @override
  String get pageRulesProbeNotice => '单次探测与页面规则分别授权。撤回单次探测会清空报告，已启用的记账规则仍可运行。';

  @override
  String get recurringMode => '执行方式';

  @override
  String get recurringAuto => '自动入账';

  @override
  String get recurringConfirm => '确认后入账';

  @override
  String get recurringRemind => '仅提醒';

  @override
  String get recurringAutoHint => '到期后自动记入账本。';

  @override
  String get recurringConfirmHint => '到期后在首页确认，可单独修改本次金额。';

  @override
  String get recurringRemindHint => '到期后提醒你，不生成账目，也不占用预算。';

  @override
  String get recurringLead => '提前提醒';

  @override
  String get recurringLeadOff => '不提前提醒';

  @override
  String recurringLeadDays(int days) {
    return '提前 $days 天';
  }

  @override
  String get recurringLeadCustom => '自定义天数';

  @override
  String get recurringLeadToday => '到期当天';

  @override
  String get recurringNotifyAfter => '入账后通知';

  @override
  String get recurringPosted => '已入账';

  @override
  String get recurringDue => '已到期';

  @override
  String get recurringUpcoming => '即将到期';

  @override
  String get recurringAwaiting => '待确认';

  @override
  String get recurringSkip => '跳过本期';

  @override
  String get recurringSkipQuestion => '本期不会入账，下一期仍按原计划执行。';

  @override
  String get recurringPost => '确认入账';

  @override
  String get recurringOnceAmount => '本次金额';

  @override
  String get recurringAmountHint => '仅修改本期金额，后续仍按原规则执行。';

  @override
  String get recurringOfflineAction => '联网后可处理云端账单';

  @override
  String get recurringActionFailed => '本期未处理，请刷新并检查账户或规则。';

  @override
  String get recurringReview => '查看待办';

  @override
  String get recurringNextDates => '接下来的到期日';

  @override
  String get recurringFeatureUpgrade => '升级 BeeCount Cloud 后可设置执行方式和提醒。';

  @override
  String get recurringAlertDenied => '系统通知未开启，仍可在首页查看提醒。';

  @override
  String get recurringAlertDue => '有周期账单到期，请打开应用查看。';

  @override
  String get recurringAlertSoon => '有周期账单即将到期。';

  @override
  String get recurringAlertPosted => '周期账单已入账，请打开应用查看。';
}

/// The translations for Chinese, as used in Taiwan (`zh_TW`).
class AppLocalizationsZhTw extends AppLocalizationsZh {
  AppLocalizationsZhTw(): super('zh_TW');

  @override
  String get statementInbox => '帳單核對';

  @override
  String get statementReminderTitle => '有新帳單待核對';

  @override
  String get statementReminderBody => '點按前往網頁核對帳單';

  @override
  String get statementInboxWeb => '在網頁中核對帳單';

  @override
  String statementInboxPending(int count) {
    return '$count 份待核對，點按前往網頁';
  }

  @override
  String get statementInboxOpenFailed => '無法開啟帳單核對網頁，請檢查瀏覽器設定。';

  @override
  String get galleryBatchTitle => '相簿多選記帳';

  @override
  String gallerySelected(int total) {
    return '已選 $total 張圖片';
  }

  @override
  String get galleryComplete => '記帳完成';

  @override
  String get galleryResult => '記帳結果';

  @override
  String galleryRetryOne(int index) {
    return '重試第 $index 張';
  }

  @override
  String get galleryRetrying => '正在重新辨識';

  @override
  String galleryRetryDetail(int index) {
    return '第 $index 張圖片 · 已儲存的帳單不會重複記帳';
  }

  @override
  String galleryProgress(int done, int total) {
    return '已處理 $done/$total 張圖片';
  }

  @override
  String gallerySummary(int success, int total, int bills) {
    return '$total 張圖片中有 $success 張已記帳，共儲存 $bills 筆。';
  }

  @override
  String galleryImageIssue(int index, String issue) {
    return '第 $index 張：$issue';
  }

  @override
  String get galleryRecognitionFailed => '辨識失敗。';

  @override
  String get galleryAttachmentFailed => '帳單已儲存，但附件儲存失敗。';

  @override
  String get galleryRetry => '重試辨識失敗的圖片';

  @override
  String agentQueryFlowCount(int count, String flow) {
    return '$count 筆$flow';
  }

  @override
  String agentQueryOpenBills(String countLabel) {
    return '查看 $countLabel';
  }

  @override
  String get agentQueryIncomeAndExpense => '收支';

  @override
  String agentQueryTotalByDate(String date, String flow) {
    return '截至$date，本月$flow';
  }

  @override
  String get agentQueryBasis => '查帳依據';

  @override
  String agentQueryReading(String scope) {
    return '正在查$scope';
  }

  @override
  String agentQueryThisMonthFlow(String flow) {
    return '本月$flow';
  }

  @override
  String agentQueryReady(String countLabel) {
    return '已查 $countLabel，整理中';
  }

  @override
  String get agentQueryReadyPrivate => '已查到結果，整理中';

  @override
  String agentQueryBasisRange(String start, String end) {
    return '$start 至 $end';
  }

  @override
  String get agentQueryStatsExcluded => '排除內部轉帳及不計收支的帳單';

  @override
  String get agentQueryStatsIncluded => '含標為不計收支的帳單，排除內部轉帳';

  @override
  String get agentQueryRetained => '文字解讀已中斷，查帳結果已保留';

  @override
  String get agentQueryResume => '繼續解讀';

  @override
  String get agentQueryRetry => '重新查帳';

  @override
  String get agentQueryReadFailed => '帳本查詢未完成';

  @override
  String get agentEvidenceScope => '查詢範圍';

  @override
  String get agentEvidenceNextPage => '下一頁';

  @override
  String get agentEvidenceLedgerChanged => '目前帳本已切換';

  @override
  String get agentEvidenceBills => '查看相關帳單';

  @override
  String agentEvidenceCount(int count) {
    return '共 $count 筆';
  }

  @override
  String get agentEvidenceFirstPage => '回到第一頁';

  @override
  String get agentEvidenceExcluded => '已依本次試算排除';

  @override
  String get agentDepthAuto => '自動';

  @override
  String get agentDepthAutoDescription => '隨問題調整，綜合回顧最多 8 輪';

  @override
  String get agentReceiptUnavailable => '原收據中有帳單已撤銷或已移出這個帳本。';

  @override
  String get agentReceiptInterrupted => '帳單已儲存，後續答覆中斷了。';

  @override
  String get agentReceiptPartlySaved => '部分帳單未能儲存，以下是已記入的帳單。';

  @override
  String get agentQueryPartial => '仍有查詢尚未完成，可以接著核對。';

  @override
  String get agentMonthlyReview => '回顧這個帳期';

  @override
  String get agentMonthlyReviewPrompt => '回顧洞察頁選取的帳期，對比上一個可比期間的收支與分類，解釋最大的變化。';

  @override
  String get agentActivityPreparing => '正在處理你的問題…';

  @override
  String get agentActivityAwaitingModel => '正在等待模型回應…';

  @override
  String get agentActivityThinking => '模型正在思考…';

  @override
  String get agentActivityGenerating => '正在整理回答…';

  @override
  String agentExecutionCompletedSummary(int count) {
    return '已完成 $count 項操作';
  }

  @override
  String get agentExecutionFailedSummary => '部分操作未完成';

  @override
  String get agentActivityUnknownTool => '本機操作';

  @override
  String get agentActivityOverview => '收支概覽';

  @override
  String get agentActivityTrend => '支出趨勢';

  @override
  String get agentActivityCategories => '支出分類';

  @override
  String get agentActivityLeafCategories => '明細分類';

  @override
  String agentActivityCategoryScope(String categories) {
    return '分類：$categories';
  }

  @override
  String agentActivityReturnedRows(int count) {
    return '已傳回 $count 筆交易';
  }

  @override
  String agentActivityReturnedGroups(int count) {
    return '已傳回 $count 個分組';
  }

  @override
  String get agentActivityTruncated => '僅傳回部分結果';

  @override
  String get agentFollowUpRotate => '換一組';

  @override
  String get agentScrollToLatest => '回到最新訊息';

  @override
  String get agentSuggestionHealthTitle => '財務健康分析';

  @override
  String get agentSuggestionHealthPrompt => '分析本月收支平衡和儲蓄率，並按月列出最近六個月的支出趨勢。根據查詢結果給出財務健康分析和建議，資料不足時說明限制。';

  @override
  String get agentSuggestionSummaryTitle => '本月支出總結';

  @override
  String get agentSuggestionSummaryPrompt => '總結本月支出，分析主要一級分類及佔比，並給出節約開支的建議。請依據實際查詢結果，資料不足時說明限制。';

  @override
  String get agentSuggestionAnalysisTitle => '分類佔比分析';

  @override
  String get agentSuggestionAnalysisPrompt => '分析本月一級分類支出佔比和主要支出類別，給出最佳化建議。不要僅憑佔比斷言某項消費不合理，資料不足時說明限制。';

  @override
  String get agentSuggestionBudgetTitle => '預算規劃建議';

  @override
  String get agentSuggestionBudgetPrompt => '根據本月收支、一級分類支出佔比和最近六個月的月度支出趨勢，提供下月分類預算規劃建議。僅提供建議，不會建立或修改預算；資料不足時說明限制。';

  @override
  String get agentSuggestionAnomalyTitle => '異常支出檢查';

  @override
  String get agentSuggestionAnomalyPrompt => '查看最近三十天的交易明細及收支概覽，指出其中值得關注的大額或重複交易，並說明判斷依據。這只是傳回明細範圍內的初步檢查，不代表全部交易的異常掃描，不把正常消費直接定性為異常。';

  @override
  String get agentSuggestionSavingTitle => '省錢小訣竅';

  @override
  String get agentSuggestionSavingPrompt => '分析本月一級分類支出佔比和最近六個月的月度支出趨勢，給出三到五條實用的省錢建議。依據實際查詢結果，不推斷未提供的個人情況；資料不足時說明限制。';

  @override
  String get agentFollowUpTitle => '繼續了解';

  @override
  String agentFollowUpRange(String start, String end) {
    return '$start 至 $end（不含結束時間）';
  }

  @override
  String get agentFollowUpAllCategories => '全部支出分類';

  @override
  String get agentFollowUpCategoryTitle => '查看分類佔比';

  @override
  String agentFollowUpCategoryPrompt(String range) {
    return '查詢 $range 的一級分類支出佔比。';
  }

  @override
  String get agentFollowUpTrendTitle => '查看支出趨勢';

  @override
  String agentFollowUpTrendPrompt(String category, String range) {
    return '按月列出 $range 中$category的支出，不做年增或月增比較。';
  }

  @override
  String get agentFollowUpCompareTitle => '查看逐月變化';

  @override
  String agentFollowUpComparePrompt(String category, String range) {
    return '按月列出 $range 中$category的支出及相鄰月份相比的變化。';
  }

  @override
  String agentFollowUpLeafTitle(String category) {
    return '細看$category';
  }

  @override
  String agentFollowUpLeafPrompt(String category, String range) {
    return '查詢 $range 中「$category」的明細分類支出佔比。';
  }

  @override
  String get agentFollowUpOverviewTitle => '查看收支概覽';

  @override
  String agentFollowUpOverviewPrompt(String range) {
    return '查詢 $range 的總收入、總支出和結餘。';
  }

  @override
  String get aiConsentTitle => '使用雲端 AI 服務前';

  @override
  String get aiConsentBody => '雲端 AI 功能會將相關資料傳送給你所設定的第三方 AI 服務商進行處理:\n\n• 傳送給誰:預設「智譜 GLM」(open.bigmodel.cn,由智譜華章營運);若你自行設定了其它第三方 AI 服務商,則傳送給你填寫的服務商。\n• 傳送什麼:你主動用於辨識/對話的內容 —— 帳單圖片、語音錄音、你輸入的文字,以及為完成辨識/分析所需的分類名稱、帳戶名稱和相關交易記錄。\n• 用途:僅用於帳單辨識、記帳與你發起的對話分析;蜜蜂記帳本身不收集、不儲存這些資料。\n\n資料由該第三方服務商依其隱私政策處理。同意後可使用雲端 AI 服務。';

  @override
  String get aiConsentAgree => '同意';

  @override
  String get aboutPrivacyPolicy => '隱私政策';

  @override
  String get aboutChangelog => '更新日誌';

  @override
  String get appTitle => '蜜蜂記帳';

  @override
  String get tabHome => '明細';

  @override
  String get tabInsights => '洞察';

  @override
  String get tabAssets => '資產';

  @override
  String get tabRecord => '記帳';

  @override
  String get tabMine => '我的';

  @override
  String get commonCancel => '取消';

  @override
  String get commonConfirm => '確定';

  @override
  String get commonSave => '儲存';

  @override
  String get commonDelete => '刪除';

  @override
  String get commonAdd => '新增';

  @override
  String get commonEdit => '編輯';

  @override
  String get commonMore => '更多';

  @override
  String get commonOk => '確定';

  @override
  String get commonKnow => '知道了';

  @override
  String get commonNo => '否';

  @override
  String get commonEmpty => '暫無資料';

  @override
  String get commonError => '錯誤';

  @override
  String get commonSuccess => '成功';

  @override
  String get commonFailed => '失敗';

  @override
  String get commonBack => '返回';

  @override
  String get commonNext => '下一步';

  @override
  String get fabActionCamera => '拍照';

  @override
  String get fabActionGallery => '相簿';

  @override
  String get fabActionVoice => '語音';

  @override
  String get fabActionVoiceDisabled => '需要啟用AI並配置 GLM API';

  @override
  String get voiceRecordingTitle => '語音記帳';

  @override
  String get voiceRecordingPreparing => '準備錄音...';

  @override
  String get voiceRecordingInProgress => '正在錄音...';

  @override
  String get voiceRecordingProcessing => '正在識別...';

  @override
  String voiceRecordingDuration(int duration) {
    return '錄音時長: $duration秒';
  }

  @override
  String get voiceRecordingSuccess => '語音記帳成功';

  @override
  String get voiceMicPermissionRestricted => '裝置管理原則限制了麥克風權限';

  @override
  String get voiceRecordingNoLedger => '未找到當前帳本';

  @override
  String get voiceRecordingNoInfo => '未識別到記帳資訊';

  @override
  String get voiceRecordingPermissionDenied => '需要麥克風權限才能錄音';

  @override
  String get voiceRecordingPermissionDeniedTitle => '需要麥克風權限';

  @override
  String get voiceRecordingPermissionDeniedMessage => '語音記帳功能需要使用麥克風權限。請在系統設定中允許蜜蜂記帳存取麥克風。';

  @override
  String voiceRecordingStartFailed(String error) {
    return '啟動錄音失敗: $error';
  }

  @override
  String voiceRecordingFailed(String error) {
    return '錄音失敗: $error';
  }

  @override
  String voiceRecordingRecognizeFailed(String error) {
    return '識別失敗: $error';
  }

  @override
  String voiceRecordingNoInfoDetected(String text) {
    return '未能識別帳單資訊: $text';
  }

  @override
  String get voiceRecordingNoSpeech => '未檢測到語音輸入';

  @override
  String get voiceRecordingHoldToTalk => '按住 說話';

  @override
  String get voiceRecordingReleaseToFinish => '鬆手結束錄音';

  @override
  String get voiceRecordingTooShort => '錄音時間過短';

  @override
  String get voiceRecordingResultLabel => '識別結果：';

  @override
  String get voiceRecordingAutoHintSpoken => '說完後停頓即可自動識別';

  @override
  String get voiceRecordingAutoHintWaiting => '請開始說話...';

  @override
  String get smartBillingVoiceTrigger => '語音觸發方式';

  @override
  String get voiceTriggerModeAuto => '自動偵測停頓';

  @override
  String get voiceTriggerModeAutoDesc => '錄音後自動判斷說完，適合短句快速記帳';

  @override
  String get voiceTriggerModeHold => '按住說話';

  @override
  String get voiceTriggerModeHoldDesc => '長按錄音、鬆開結束，適合一次說較多內容';

  @override
  String get smartBillingVoiceSilenceTimeout => '停頓結束時長';

  @override
  String smartBillingVoiceSilenceTimeoutValue(String seconds) {
    return '停頓 $seconds 秒後自動結束辨識';
  }

  @override
  String get commonPrevious => '上一步';

  @override
  String get commonFinish => '完成';

  @override
  String get commonClose => '關閉';

  @override
  String get commonOther => '其他';

  @override
  String get commonYesterday => '昨天';

  @override
  String get commonDayBeforeYesterday => '前天';

  @override
  String get commonDayAfterTomorrow => '後天';

  @override
  String get commonSearch => '搜尋';

  @override
  String get commonNoteHint => '備註…';

  @override
  String get commonSettings => '設定';

  @override
  String get commonGoSettings => '前往設定';

  @override
  String get commonLanguage => '語言';

  @override
  String get commonCurrent => '當前';

  @override
  String get commonTutorial => '教學';

  @override
  String get commonConfigure => '配置';

  @override
  String get commonPressAgainToExit => '再按一次退出應用程式';

  @override
  String get commonWeekdayMonday => '星期一';

  @override
  String get commonWeekdayTuesday => '星期二';

  @override
  String get commonWeekdayWednesday => '星期三';

  @override
  String get commonWeekdayThursday => '星期四';

  @override
  String get commonWeekdayFriday => '星期五';

  @override
  String get commonWeekdaySaturday => '星期六';

  @override
  String get commonWeekdaySunday => '星期日';

  @override
  String get homeIncome => '收入';

  @override
  String get homeExpense => '支出';

  @override
  String get homeBalance => '結餘';

  @override
  String get homeNoRecords => '還沒有記帳';

  @override
  String get homeSelectDate => '選擇日期';

  @override
  String get homeAppTitle => '蜜蜂記帳';

  @override
  String get homeSearch => '搜尋';

  @override
  String homeYear(int year) {
    return '$year年';
  }

  @override
  String homeMonth(String month) {
    return '$month月';
  }

  @override
  String get homeNoRecordsSubtext => '點擊底部加號，馬上記一筆';

  @override
  String homeAnnualReportReminder(int year) {
    return '$year年度帳單已生成，回顧你的財務足跡';
  }

  @override
  String get homeAnnualReportView => '查看';

  @override
  String get widgetTodayExpense => '今日支出';

  @override
  String get widgetConsumptionRhythmTitle => '消費節奏';

  @override
  String get widgetConsumptionRhythmRange => '近 30 天';

  @override
  String get widgetConsumptionRhythmStable => '消費很均勻';

  @override
  String get widgetConsumptionRhythmIncrease => '比上週更快';

  @override
  String get widgetConsumptionRhythmDecrease => '比上週更穩';

  @override
  String get widgetConsumptionRhythmEmpty => '本月還沒有支出';

  @override
  String get widgetBeeTrailTitle => '記帳連續蜂跡';

  @override
  String get widgetBeeTrailStreakSuffix => '天';

  @override
  String get widgetBeeTrailCompletion => '近 28 天完成率';

  @override
  String get widgetBeeTrailEmpty => '今天記一筆，點亮第一格';

  @override
  String get widgetTodayIncome => '今日收入';

  @override
  String get widgetMonthExpense => '本月支出';

  @override
  String get widgetMonthIncome => '本月收入';

  @override
  String get widgetMonthSuffix => '月';

  @override
  String get widgetToday => '今日';

  @override
  String get widgetFrequentCategories => '常用分類';

  @override
  String get widgetNoFrequentCategories => '暫無常用分類';

  @override
  String get widgetAccountBalances => '帳戶餘額';

  @override
  String get widgetSpendingShare => '支出占比';

  @override
  String get widgetAddExpense => '記一筆';

  @override
  String get widgetQuickAddLabel => '記一筆';

  @override
  String get widgetBudgetTotal => '總額';

  @override
  String get widgetBudgetRemaining => '剩';

  @override
  String get widgetNoBudget => '未設預算';

  @override
  String get widgetNoTransactions => '暫無交易';

  @override
  String get widgetRecentTransactions => '最近交易';

  @override
  String get widgetNoAccounts => '暫無帳戶';

  @override
  String get searchTitle => '搜尋';

  @override
  String get searchHint => '搜尋備註、分類或金額...';

  @override
  String get searchCategoryHint => '搜尋分類名稱...';

  @override
  String get searchCategoryFilter => '分類篩選';

  @override
  String get searchMinAmount => '最小金額';

  @override
  String get searchMaxAmount => '最大金額';

  @override
  String get searchNoInput => '輸入關鍵詞開始搜尋';

  @override
  String get searchNoResults => '未找到符合的結果';

  @override
  String get searchBatchMode => '批次操作';

  @override
  String searchBatchModeWithCount(Object selected, Object total) {
    return '批次操作 ($selected/$total)';
  }

  @override
  String get searchExitBatchMode => '退出批次操作';

  @override
  String get searchSelectAll => '全選';

  @override
  String get searchDeselectAll => '取消全選';

  @override
  String searchSelectedCount(Object count) {
    return '已選擇 $count 項';
  }

  @override
  String get searchBatchSetNote => '設定備註';

  @override
  String get searchBatchChangeCategory => '調整分類';

  @override
  String get reportNetExpense => '淨支出';

  @override
  String get reportCashFlow => '資金流水';

  @override
  String get reportSubsequentRefunds => '後續退款';

  @override
  String get reportTransferFee => '轉帳手續費';

  @override
  String get reportThisPeriod => '只看本期';

  @override
  String get reportCalendarMonth => '自然月';

  @override
  String get searchBatchAllHistory => '全部歷史';

  @override
  String get searchBatchBlocked => '以下帳單有關聯款項，暫不能刪除。本次尚未刪除任何帳單。';

  @override
  String get searchBatchViewLinked => '查看關聯款項';

  @override
  String get searchBatchViewRefund => '查看關聯退款';

  @override
  String searchBatchOnlyEligible(int count) {
    return '僅刪除 $count 筆可刪記錄';
  }

  @override
  String get searchBatchFailed => '刪除失敗，未刪除任何帳單。請檢查後重試。';

  @override
  String get searchBatchScopeChanged => '帳單或選擇範圍已變更，本次操作已取消。請重新核對。';

  @override
  String searchBatchDeletedCount(int count, int kept) {
    return '已刪除 $count 筆，保留關聯帳單 $kept 筆';
  }

  @override
  String get searchBatchDeleteConfirmTitle => '確認刪除';

  @override
  String searchBatchDeleteConfirmMessage(int count) {
    return '確定要刪除選中的 $count 筆記帳嗎?\n此操作無法復原。';
  }

  @override
  String get searchBatchSetNoteTitle => '批次設定備註';

  @override
  String searchBatchSetNoteMessage(Object count) {
    return '將為選中的 $count 筆記帳設定相同的備註';
  }

  @override
  String get searchBatchSetNoteHint => '輸入備註內容 (留空則清空備註)';

  @override
  String searchBatchDeleteSuccess(int count) {
    return '成功刪除 $count 筆記帳';
  }

  @override
  String searchBatchDeleteFailed(Object error) {
    return '刪除失敗: $error';
  }

  @override
  String searchBatchSetNoteSuccess(Object count) {
    return '成功為 $count 筆記帳設定備註';
  }

  @override
  String searchBatchSetNoteFailed(Object error) {
    return '設定備註失敗: $error';
  }

  @override
  String searchBatchChangeCategorySuccess(Object count) {
    return '成功為 $count 筆記帳調整分類';
  }

  @override
  String searchBatchChangeCategoryFailed(Object error) {
    return '調整分類失敗: $error';
  }

  @override
  String searchResultsCount(int count) {
    return '共 $count 條結果';
  }

  @override
  String get searchSummaryIncome => '收入';

  @override
  String get searchSummaryExpense => '支出';

  @override
  String get searchFilterTitle => '篩選';

  @override
  String get searchAmountFilter => '金額篩選';

  @override
  String get searchDateFilter => '時間篩選';

  @override
  String get searchStartDate => '開始日期';

  @override
  String get searchEndDate => '結束日期';

  @override
  String get searchNotSet => '未設定';

  @override
  String get searchClearFilter => '清空篩選';

  @override
  String get searchBatchCategoryTransferError => '選中的交易包含轉帳，無法修改分類';

  @override
  String get searchBatchCategoryTypeError => '選中的交易類型不一致，請選擇全部為收入或全部為支出的交易';

  @override
  String get searchDateStart => '開始';

  @override
  String get searchDateEnd => '結束';

  @override
  String get analyticsMonth => '月';

  @override
  String get analyticsYear => '年';

  @override
  String get insightsDefaultScope => '洞察預設檢視';

  @override
  String get insightsSwipeYear => '上滑到下一年，下滑到上一年';

  @override
  String get analyticsAll => '全部';

  @override
  String get analyticsCategoryRanking => '分類排行';

  @override
  String get analyticsTotalAmount => '總計';

  @override
  String get analyticsNoDataSubtext => '可左右滑動切換週期，或點擊按鈕切換收入/支出';

  @override
  String get analyticsSwipeHint => '左右滑動切換週期';

  @override
  String analyticsSwitchTo(String type) {
    return '切換到$type';
  }

  @override
  String get analyticsTipHeader => '提示：頂部膠囊可切換月/年/全部';

  @override
  String get analyticsSwipeToSwitch => '橫滑切換';

  @override
  String get analyticsAllYears => '全部年份';

  @override
  String get analyticsToday => '今天';

  @override
  String get splashAppName => '蜜蜂記帳';

  @override
  String get splashSlogan => '一筆一蜜';

  @override
  String get splashSecurityTitle => '開源資料安全';

  @override
  String get splashSecurityFeature1 => '• 資料本地儲存，隱私完全自控';

  @override
  String get splashSecurityFeature2 => '• 開源程式碼透明，安全值得信賴';

  @override
  String get splashSecurityFeature3 => '• 可選雲端同步，多裝置資料一致';

  @override
  String get splashPreparingRecords => '正在準備你的記錄';

  @override
  String get splashSecuritySummary => '本機儲存 · 開源透明';

  @override
  String get splashSecurityCaption => '雲端同步由你選擇，資料始終由你掌握';

  @override
  String get splashSecurityLocalTitle => '資料本機儲存';

  @override
  String get splashSecurityOpenTitle => '開源程式碼透明';

  @override
  String get splashSecuritySyncTitle => '可選雲端同步';

  @override
  String get splashSecurityFootnote => '無需帳號也能開始記錄，雲端同步由你選擇。';

  @override
  String get splashInitializing => '正在初始化資料...';

  @override
  String get ledgersTitle => '帳本管理';

  @override
  String get ledgersNew => '新建帳本';

  @override
  String get ledgersClear => '清空帳單';

  @override
  String ledgersClearMessage(Object name) {
    return '確定要清空帳本「$name」的所有帳單嗎？此操作不可復原。\n帳本本身會保留，僅刪除帳單資料。';
  }

  @override
  String get ledgerDefaultName => '預設帳本';

  @override
  String get ledgersEdit => '編輯帳本';

  @override
  String get ledgersDelete => '刪除帳本';

  @override
  String get ledgersDeleteConfirm => '刪除帳本';

  @override
  String get ledgersDeleteMessage => '確定要刪除該帳本及其全部記錄嗎？此操作不可復原。\\n若雲端存在備份，也會一併刪除。';

  @override
  String get ledgersDeleted => '已刪除';

  @override
  String get ledgersDeleteFailed => '刪除失敗';

  @override
  String get ledgersClearTitle => '清空帳單';

  @override
  String get ledgersClearSuccess => '帳本已清空';

  @override
  String get ledgersDeleteLocal => '僅移除本機副本';

  @override
  String get ledgersDeleteLocalTitle => '僅移除本機副本';

  @override
  String ledgersDeleteLocalMessage(Object name) {
    return '從本機移除「$name」？雲端資料會保留，未同步的變更將遺失。再次同步時，此帳本可能重新出現。';
  }

  @override
  String get ledgersDeleteLocalSuccess => '已從本機移除帳本';

  @override
  String get ledgersName => '名稱';

  @override
  String get ledgersDefaultLedgerName => '預設帳本';

  @override
  String get ledgersCurrency => '幣種';

  @override
  String get ledgersMonthStartDay => '每月起始日';

  @override
  String get ledgersMonthStartDayHint => '統計與預算按該日作為每月週期起點（1-28）';

  @override
  String get ledgersMonthStartDayNatural => '1日（自然月）';

  @override
  String ledgersMonthStartDayValue(int day) {
    return '每月$day日';
  }

  @override
  String get ledgersSelectCurrency => '選擇幣種';

  @override
  String get ledgersSearchCurrency => '搜尋：中文或代碼';

  @override
  String get ledgersCreate => '建立';

  @override
  String get ledgersActions => '帳本操作';

  @override
  String ledgersRecords(String count) {
    return '筆數：$count';
  }

  @override
  String ledgersBalance(String balance) {
    return '餘額：$balance';
  }

  @override
  String get ledgerCardDownloadCloud => '下載雲帳本';

  @override
  String get ledgersLocal => '本地帳本';

  @override
  String get ledgersRemote => '雲端帳本';

  @override
  String get ledgersEmpty => '暫無帳本';

  @override
  String get ledgersRestoreAll => '全部恢復';

  @override
  String ledgersSwitched(String name) {
    return '已切換到帳本「$name」';
  }

  @override
  String get ledgersDownloadTitle => '下載帳本';

  @override
  String ledgersDownloadMessage(String name) {
    return '確認下載帳本「$name」到本地？';
  }

  @override
  String get ledgersDownloading => '下載中...';

  @override
  String ledgersDownloadSuccess(String name) {
    return '帳本「$name」下載成功';
  }

  @override
  String get ledgersDownload => '下載';

  @override
  String get ledgersDeleteRemote => '刪除雲端帳本';

  @override
  String get ledgersDeleteRemoteConfirm => '刪除雲端帳本';

  @override
  String ledgersDeleteRemoteMessage(String name) {
    return '確認刪除雲端帳本「$name」？此操作無法復原。';
  }

  @override
  String get ledgersDeleting => '刪除中...';

  @override
  String get ledgersDeleteRemoteSuccess => '已刪除雲端帳本';

  @override
  String get ledgersCannotDeleteLastOne => '無法刪除最後一個帳本';

  @override
  String get ledgersRestoreAllTitle => '批次恢復';

  @override
  String ledgersRestoreAllMessage(int count) {
    return '確認恢復所有雲端帳本？共 $count 個。';
  }

  @override
  String get ledgersRestoring => '恢復中...';

  @override
  String get ledgersRestoreComplete => '恢復完成';

  @override
  String ledgersRestoreResult(int success, int failed) {
    return '成功: $success，失敗: $failed';
  }

  @override
  String get categoryTitle => '分類管理';

  @override
  String get categoryGlobalLibrary => '全域分類庫';

  @override
  String get ledgerCategoriesTitle => '帳本分類設定';

  @override
  String get ledgerCategoriesEntry => '為每個帳本單獨選擇和排列分類';

  @override
  String get ledgerCategoriesHint => '停用分類不影響歷史帳單。拖曳把手調整自訂順序。選擇「按筆數」或「最近使用」時，記帳頁會自動排序。';

  @override
  String get ledgerCategoriesReset => '還原全域設定';

  @override
  String get ledgerCategoriesOwnerOnly => '此帳本的分類由帳本擁有者設定。';

  @override
  String get ledgerCategoriesDiscard => '放棄本次修改？';

  @override
  String get ledgerCategoriesDiscardHint => '這個帳本尚未儲存的分類選擇和排序會遺失。';

  @override
  String get ledgerCategoriesConflict => '其他裝置已修改這份帳本分類設定。要用本次修改覆蓋最新設定嗎？';

  @override
  String get categoryIconGroupBasic => '基礎';

  @override
  String get categoryIconGroupFoodDining => '餐飲美食';

  @override
  String get categoryIconGroupTransportation => '交通出行';

  @override
  String get categoryIconGroupShopping => '購物消費';

  @override
  String get categoryIconGroupHomeLiving => '居住生活';

  @override
  String get categoryIconGroupRenovation => '裝修建材';

  @override
  String get categoryIconGroupGroceries => '食材飲品';

  @override
  String get categoryIconGroupTravel => '旅行戶外';

  @override
  String get categoryIconGroupFamily => '家庭育兒';

  @override
  String get categoryIconGroupCommunicationDevices => '通訊裝置';

  @override
  String get categoryIconGroupEntertainmentLeisure => '娛樂休閒';

  @override
  String get categoryIconGroupHealthMedical => '健康醫療';

  @override
  String get categoryIconGroupEducationLearning => '教育學習';

  @override
  String get categoryIconGroupPetsAnimals => '寵物動物';

  @override
  String get categoryIconGroupClothingBeauty => '服飾美容';

  @override
  String get categoryIconGroupOtherMiscellaneous => '其他雜項';

  @override
  String get categoryIconGroupWorkCareer => '工作職業';

  @override
  String get categoryIconGroupFinance => '金融理財';

  @override
  String get categoryIconGroupRewardsGifts => '獎勵禮品';

  @override
  String get categoryIconGroupInvestmentReturns => '投資收益';

  @override
  String get categoryIconGroupOtherIncome => '其他收入';

  @override
  String get categoryGenerateDefault => '產生預設分類';

  @override
  String get categoryGenerateDefaultFlat => '一級分類';

  @override
  String get categoryGenerateDefaultHierarchical => '二級分類';

  @override
  String get categoryGenerateDefaultHint => '現有分類會保留，同名的預設分類會略過。';

  @override
  String categoryGenerateDefaultSuccess(int count) {
    return '已產生 $count 個預設分類';
  }

  @override
  String get categoryGenerateDefaultNoChanges => '預設分類已存在，無需產生';

  @override
  String get categoryGenerateDefaultFailed => '產生預設分類失敗，請重試';

  @override
  String get categoryNew => '新建分類';

  @override
  String get categoryExpense => '支出分類';

  @override
  String get categoryIncome => '收入分類';

  @override
  String get categoryEmpty => '暫無分類';

  @override
  String get categoryDefault => '預設分類';

  @override
  String get categoryReorderTip => '長按分類可拖曳調整順序';

  @override
  String categoryLoadFailed(String error) {
    return '載入失敗: $error';
  }

  @override
  String get iconPickerTitle => '選擇圖示';

  @override
  String get iconCategoryTransport => '交通';

  @override
  String get iconCategoryShopping => '購物';

  @override
  String get iconCategoryEntertainment => '娛樂';

  @override
  String get iconCategoryLife => '生活';

  @override
  String get iconCategoryHealth => '健康';

  @override
  String get iconCategoryEducation => '學習';

  @override
  String get iconCategoryWork => '工作';

  @override
  String get iconCategoryFinance => '理財';

  @override
  String get iconCategoryReward => '獎勵';

  @override
  String get iconCategoryOther => '其他';

  @override
  String get iconCategoryDining => '餐飲';

  @override
  String get importTitle => '匯入帳單';

  @override
  String get importBillType => '帳單類型';

  @override
  String get importBillTypeGeneric => '通用CSV';

  @override
  String get importBillTypeAlipay => '支付寶';

  @override
  String get importBillTypeWechat => '微信';

  @override
  String get importChooseFile => '選擇檔案';

  @override
  String get importNoFileSelected => '未選擇檔案';

  @override
  String get importHint => '提示：請選擇一個檔案開始匯入（支援 CSV/TSV/XLSX）';

  @override
  String get importReading => '讀取檔案中…';

  @override
  String get importPreparing => '準備中…';

  @override
  String importColumnNumber(Object number) {
    return '第$number列';
  }

  @override
  String get importConfirmMapping => '確認對應';

  @override
  String get importCategoryMapping => '分類對應';

  @override
  String get importNoDataParsed => '未解析到任何資料，請返回上一頁檢查 CSV 內容或分隔符。';

  @override
  String get importFieldDate => '日期';

  @override
  String get importFieldType => '類型';

  @override
  String get importFieldAmount => '金額';

  @override
  String get importFieldCategory => '分類';

  @override
  String get importFieldAccount => '帳戶';

  @override
  String get importFieldNote => '備註';

  @override
  String get importPreview => '資料預覽';

  @override
  String importPreviewLimit(Object shown, Object total) {
    return '僅預覽前 $shown 行，共 $total 行';
  }

  @override
  String get importCategoryNotSelected => '未選擇\"分類\"列，請點擊\"上一步\"返回並設定\"分類\"的列，再繼續。';

  @override
  String get importCategoryMappingDescription => '請將左側\"源分類名\"對應到系統內已有分類（或保持原名自動建立/合併）';

  @override
  String get importKeepOriginalName => '保持原名（自動建立/合併）';

  @override
  String importProgress(Object fail, Object ok) {
    return '匯入中… 成功 $ok，失敗 $fail';
  }

  @override
  String get importCancelImport => '取消匯入';

  @override
  String get importCompleteTitle => '匯入完成';

  @override
  String get importSelectCategoryFirst => '請先選擇\"分類\"列再繼續';

  @override
  String get importNextStep => '下一步';

  @override
  String get importPreviousStep => '上一步';

  @override
  String get importStartImport => '開始匯入';

  @override
  String get importAutoDetect => '自動檢測';

  @override
  String get importInProgress => '正在匯入…';

  @override
  String importProgressDetail(Object done, Object fail, Object ok, Object total) {
    return '已完成：$done/$total，成功 $ok，失敗 $fail';
  }

  @override
  String get importBackgroundImport => '背景匯入';

  @override
  String get importCancelled => '（已取消）';

  @override
  String importCompleted(Object cancelled, Object fail, Object ok) {
    return '匯入完成$cancelled：成功 $ok 條，失敗 $fail 條';
  }

  @override
  String importDuplicateTransactions(int count) {
    return '跳過 $count 筆已記錄的帳單';
  }

  @override
  String importSkippedNonTransactionTypes(int count) {
    return '跳過 $count 條非收支記錄（債務等）';
  }

  @override
  String importTransactionFailed(Object error) {
    return '匯入失敗，已回滾所有更改：$error';
  }

  @override
  String importFileOpenError(String error) {
    return '無法開啟檔案選擇器：$error';
  }

  @override
  String get mineTitle => '我的';

  @override
  String get mineReminder => '提醒設定';

  @override
  String get mineImport => '匯入資料';

  @override
  String get mineExport => '匯出資料';

  @override
  String get mineCloud => '雲服務';

  @override
  String get mineUpdate => '檢查更新';

  @override
  String get mineLanguageSettings => '語言';

  @override
  String get languageTitle => '語言設定';

  @override
  String get languageChinese => '中文';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageSystemDefault => '跟隨系統';

  @override
  String get deleteConfirmTitle => '刪除確認';

  @override
  String get deleteConfirmMessage => '確定要刪除這條記帳嗎？';

  @override
  String get mineSlogan => '蜜蜂記帳，一筆一蜜';

  @override
  String get mineDisplayNameEditTitle => '設定暱稱';

  @override
  String get mineDisplayNameHint => '輸入暱稱';

  @override
  String get mineDisplayNameSaved => '暱稱已更新';

  @override
  String get mineGreetingMorning => '早安';

  @override
  String get mineGreetingNoon => '中午好';

  @override
  String get mineGreetingAfternoon => '午安';

  @override
  String get mineGreetingEvening => '晚安';

  @override
  String get mineGreetingNight => '夜深了';

  @override
  String mineGreetingNamed(String greeting, String name) {
    return '$greeting，$name';
  }

  @override
  String get mineProfileEditTitle => '編輯資料';

  @override
  String get headerSkinTitle => '皮膚';

  @override
  String get headerSkinSubtitle => '跟隨主題色,疊在頁首之上';

  @override
  String get headerSkinGroupBasic => '基礎';

  @override
  String get headerSkinGroupAnniversary => '週年紀念';

  @override
  String get headerSkinGroupGradient => '漸層';

  @override
  String get headerSkinGroupScene => '場景';

  @override
  String get headerSkinGroupPattern => '圖案';

  @override
  String get headerSkinGroupGeometric => '幾何藝術';

  @override
  String get headerSkinNone => '純色';

  @override
  String get headerSkinAnniversary => '一歲星座';

  @override
  String get headerSkinAnnivCake => '週年蛋糕';

  @override
  String get headerSkinTabAll => '全部';

  @override
  String get headerSkinTabAnimated => '動態';

  @override
  String get headerSkinTabStatic => '靜態';

  @override
  String get headerSkinAnimatedBadge => '動';

  @override
  String get headerSkinFixedPalette => '自帶配色';

  @override
  String personalizeLockedBySkin(String skin) {
    return '目前皮膚「$skin」自帶配色,主題色已隨皮膚設定,暫不可更改。換回其它皮膚即可恢復你原來的顏色。';
  }

  @override
  String get personalizeFixedSkinAction => '換皮膚';

  @override
  String get headerSkinAurora => '極光';

  @override
  String get headerSkinMountains => '山巒';

  @override
  String get headerSkinBokeh => '光斑';

  @override
  String get headerSkinWaves => '波浪';

  @override
  String get headerSkinSunset => '日落';

  @override
  String get headerSkinClouds => '雲朵';

  @override
  String get headerSkinExample => '示例';

  @override
  String get headerSkinHoneycomb => '蜂巢';

  @override
  String get headerSkinStarry => '星河';

  @override
  String get headerSkinStripes => '斜紋';

  @override
  String get headerSkinSkyline => '城市';

  @override
  String get headerSkinSakura => '櫻花';

  @override
  String get headerSkinMeteor => '流星';

  @override
  String get headerSkinMemphis => '孟菲斯';

  @override
  String get headerSkinSilk => '絲帶';

  @override
  String get headerSkinBubbles => '氣泡';

  @override
  String get headerSkinGalaxy => '星系';

  @override
  String get headerSkinLowPoly => '低多邊形';

  @override
  String get headerSkinPrism => '稜鏡';

  @override
  String get headerSkinTerrazzo => '水磨石';

  @override
  String get mineAvatarTitle => '頭像設定';

  @override
  String get mineAvatarFromGallery => '從相簿選擇';

  @override
  String get mineAvatarFromCamera => '拍照';

  @override
  String get mineAvatarDelete => '刪除頭像';

  @override
  String get annualInviteName => '一筆一光年';

  @override
  String get annualInviteDay => '你點亮了 1 天';

  @override
  String annualInviteYear(String year) {
    return '$year 年度帳單';
  }

  @override
  String annualInviteDays(String days) {
    return '你點亮了 $days 天';
  }

  @override
  String annualInviteEntries(String entries) {
    return '你記下的 $entries 筆收支，連成了星圖。';
  }

  @override
  String get annualInviteShort => '每一筆，都是一顆星';

  @override
  String get annualInviteOne => '這一筆，也值得記住';

  @override
  String get annualInviteQuiet => '你的年度星圖已就緒';

  @override
  String get annualInvitePrivacy => '回顧這一年，金額預設隱藏。';

  @override
  String annualInviteStart(String year) {
    return '進入我的 $year';
  }

  @override
  String get annualInviteMute => '以後不再提醒我看年報';

  @override
  String get annualInviteMuted => '已關閉今後的年報提醒';

  @override
  String get annualInviteSetting => '跨年時提醒我查看年報';

  @override
  String get annualInviteUndo => '復原';

  @override
  String get annualInviteOpen => '查看';

  @override
  String get annualInviteClose => '收起本年度提示條';

  @override
  String get annualInviteFailed => '暫時無法開啟年報';

  @override
  String get annualInviteRetry => '重新載入';

  @override
  String get annualInviteReturn => '返回';

  @override
  String get annualInviteWait => '正在點亮星圖…';

  @override
  String get annualStoryTitle => '一筆一光年';

  @override
  String get annualStoryFailed => '暫時無法開啟沉浸版，請再試一次。';

  @override
  String get annualReportTitle => '年度帳單';

  @override
  String annualReportSubtitle(int year) {
    return '回顧你的$year年財務足跡';
  }

  @override
  String get annualReportEntrySubtitle => '生成專屬年度報告，分享你的記帳故事';

  @override
  String annualReportNoData(int year) {
    return '暫無$year年資料';
  }

  @override
  String get annualReportPage1Title => '年度總覽';

  @override
  String annualReportPage1Subtitle(int year) {
    return '$year年記帳之旅';
  }

  @override
  String get annualReportTotalDays => '記帳天數';

  @override
  String get annualReportTotalRecords => '記帳筆數';

  @override
  String get annualReportTotalIncome => '總收入';

  @override
  String get annualReportTotalExpense => '總支出';

  @override
  String get annualReportNetSavings => '年度結餘';

  @override
  String get annualReportPage2Title => '支出分析';

  @override
  String get annualReportPage2Subtitle => '你的錢花在哪了';

  @override
  String get annualReportPage3Title => '月度趨勢';

  @override
  String get annualReportPage3Subtitle => '12個月的收支變化';

  @override
  String get annualReportHighestMonth => '支出最高月份';

  @override
  String get annualReportLowestMonth => '支出最低月份';

  @override
  String get annualReportPage4Title => '特別時刻';

  @override
  String get annualReportPage4Subtitle => '那些值得銘記的帳單';

  @override
  String get annualReportLargestExpense => '年度最大支出';

  @override
  String get annualReportLargestIncome => '年度最大收入';

  @override
  String get annualReportFirstRecord => '第一筆記錄';

  @override
  String get annualReportPage5Title => '年度成就';

  @override
  String get annualReportPage5Subtitle => '你的記帳成就徽章';

  @override
  String get annualReportAchievementConsistent => '持之以恆';

  @override
  String annualReportAchievementConsistentDesc(int days) {
    return '連續記帳超過$days天';
  }

  @override
  String get annualReportAchievementSaver => '精打細算';

  @override
  String get annualReportAchievementSaverDesc => '年度結餘為正';

  @override
  String get annualReportAchievementDetail => '明察秋毫';

  @override
  String annualReportAchievementDetailDesc(int count) {
    return '記帳筆數超過$count筆';
  }

  @override
  String get annualReportShareButton => '生成分享海報';

  @override
  String get annualReportGenerating => '正在生成年度報告...';

  @override
  String get annualReportSaveSuccess => '年度報告海報已儲存';

  @override
  String get sharePosterAppName => '蜜蜂記帳';

  @override
  String get sharePosterSlogan => '一筆一蜜，記錄美好生活';

  @override
  String get appPromoTagOpenSource => '開源';

  @override
  String get appPromoTagFree => '免費';

  @override
  String get appPromoFooterText => '讓每一筆都有跡可循';

  @override
  String userProfileJourneyYears(int years) {
    return '記帳達人 $years 年';
  }

  @override
  String get userProfileJourneyOneYear => '記帳滿一年';

  @override
  String get userProfileJourneyHalfYear => '堅持記帳半年';

  @override
  String get userProfileJourneyThreeMonths => '記帳三個月';

  @override
  String get userProfileJourneyOneMonth => '記帳滿一個月';

  @override
  String get userProfileJourneyOneWeek => '記帳一週';

  @override
  String get userProfileJourneyStart => '開始記帳之旅';

  @override
  String get userProfileDailyAverage => '日均記帳';

  @override
  String get sharePosterSave => '儲存到相簿';

  @override
  String get sharePosterShare => '分享';

  @override
  String get sharePosterHideIncome => '隱藏收入';

  @override
  String get sharePosterShowIncome => '顯示收入';

  @override
  String get sharePosterSaveSuccess => '已儲存到相簿';

  @override
  String get shareGuidanceCopied => '文案已複製';

  @override
  String get sharePosterSaveFailed => '儲存失敗';

  @override
  String get sharePosterPermissionDenied => '相簿權限被拒絕，請在設定中開啟';

  @override
  String get sharePosterGenerating => '生成中...';

  @override
  String get sharePosterGenerateFailed => '生成海報失敗，請重試';

  @override
  String get sharePosterNoLedger => '請先選擇一個帳本';

  @override
  String get sharePosterYearTitle => '我的記帳年度報告';

  @override
  String get sharePosterYearSubtitle => '用數據記錄生活 用理性規劃未來';

  @override
  String get sharePosterLedgerTitle => '帳本統計報告';

  @override
  String get sharePosterRecordDays => '記帳天數';

  @override
  String get sharePosterRecordCount => '記帳筆數';

  @override
  String get sharePosterTotalExpense => '總支出';

  @override
  String get sharePosterTotalIncome => '總收入';

  @override
  String get sharePosterYearBalance => '年度結餘';

  @override
  String get sharePosterYearDeficit => '年度赤字';

  @override
  String get sharePosterBalance => '總結餘';

  @override
  String get sharePosterAvgMonthlyExpense => '月均支出';

  @override
  String get sharePosterAvgMonthlyIncome => '月均收入';

  @override
  String get sharePosterAvgDailyExpense => '日均支出';

  @override
  String get sharePosterMaxExpenseMonth => '支出最高月份';

  @override
  String get sharePosterTopExpense => 'TOP 3 支出';

  @override
  String get sharePosterLedgerName => '帳本名稱';

  @override
  String get sharePosterUnitDay => '天';

  @override
  String get sharePosterUnitCount => '筆';

  @override
  String get sharePosterUnitYuan => '元';

  @override
  String userProfilePosterStartDate(String date) {
    return '記帳始於 $date';
  }

  @override
  String get userProfilePosterRecordDays => '記帳天數';

  @override
  String get userProfilePosterDaysUnit => '天';

  @override
  String get userProfilePosterRecordCount => '記帳筆數';

  @override
  String get userProfilePosterCountUnit => '筆';

  @override
  String get userProfilePosterLedgerCount => '帳本數量';

  @override
  String get userProfilePosterLedgerUnit => '本';

  @override
  String get mineDaysCount => '記帳天數';

  @override
  String get mineTotalRecords => '總筆數';

  @override
  String get mineCurrentBalance => '帳本結餘';

  @override
  String get mineCloudService => '雲服務';

  @override
  String get mineCloudServiceLoading => '載入中…';

  @override
  String get mineCloudServiceOffline => '預設模式 (離線)';

  @override
  String get mineCloudServiceCustom => '自訂 Supabase';

  @override
  String get mineCloudServiceWebDAV => '自訂雲服務 (WebDAV)';

  @override
  String get mineSyncTitle => '同步';

  @override
  String get mineSyncNotLoggedIn => '未登入';

  @override
  String get mineSyncNotConfigured => '未設定雲端';

  @override
  String get mineSyncNoRemote => '雲端暫無資料';

  @override
  String mineSyncInSync(Object count) {
    return '已同步 (本地$count條)';
  }

  @override
  String get mineSyncInSyncSimple => '已同步';

  @override
  String mineSyncLocalNewer(Object count) {
    return '本機有更新 (本機$count條, 建議上傳)';
  }

  @override
  String get mineSyncLocalNewerSimple => '本機有更新';

  @override
  String get mineSyncCloudNewer => '雲端有更新 (建議下載同步)';

  @override
  String get mineSyncCloudNewerSimple => '雲端有更新';

  @override
  String get mineSyncDifferent => '本機與雲端有差異，建議下載對比';

  @override
  String get mineSyncError => '狀態取得失敗';

  @override
  String get mineSyncDetailTitle => '同步狀態詳情';

  @override
  String mineSyncLocalRecords(Object count) {
    return '本地記錄數: $count';
  }

  @override
  String mineSyncCloudRecords(Object count) {
    return '雲端記錄數: $count';
  }

  @override
  String mineSyncCloudLatest(Object time) {
    return '雲端最新記帳時間: $time';
  }

  @override
  String mineSyncLocalFingerprint(Object fingerprint) {
    return '本地指紋: $fingerprint';
  }

  @override
  String mineSyncCloudFingerprint(Object fingerprint) {
    return '雲端指紋: $fingerprint';
  }

  @override
  String mineSyncMessage(Object message) {
    return '說明: $message';
  }

  @override
  String get mineUploadTitle => '上傳';

  @override
  String get mineUploadNeedLogin => '需登入';

  @override
  String get mineUploadNeedCloudService => '僅限雲端服務模式可用';

  @override
  String get mineUploadInProgress => '正在上傳中…';

  @override
  String get mineUploadRefreshing => '重新整理中…';

  @override
  String get mineUploadSynced => '已同步';

  @override
  String get mineUploadSuccess => '已上傳';

  @override
  String get mineUploadSuccessMessage => '當前帳本已同步到雲端';

  @override
  String get mineDownloadTitle => '下載同步';

  @override
  String get mineDownloadNeedCloudService => '僅限雲端服務模式可用';

  @override
  String get mineDownloadComplete => '同步完成';

  @override
  String mineDownloadResult(Object inserted) {
    return '新增 $inserted 筆帳單';
  }

  @override
  String get mineLoginTitle => '登入';

  @override
  String get mineLoginSubtitle => '僅在同步時需要';

  @override
  String get cloudReloginTitle => '重新登入';

  @override
  String get cloudReloginSuccess => '已重新登入';

  @override
  String get cloudReloginFailed => '重新登入失敗';

  @override
  String get mineLoggedInEmail => '已登入';

  @override
  String get mineLogoutSubtitle => '點擊可退出登入';

  @override
  String get mineLogoutConfirmTitle => '退出登入';

  @override
  String get mineLogoutConfirmMessage => '確定要退出當前帳號登入嗎？\n退出後將無法使用雲同步功能。';

  @override
  String get mineLogoutButton => '退出';

  @override
  String get mineAutoSyncTitle => '自動同步帳本';

  @override
  String get mineAutoSyncSubtitle => '記帳後自動上傳到雲端';

  @override
  String get mineAutoSyncNeedLogin => '需登入後可開啟';

  @override
  String get mineImportProgressTitle => '後台匯入中…';

  @override
  String mineImportProgressSubtitle(Object done, Object fail, Object ok, Object total) {
    return '進度：$done/$total，成功 $ok，失敗 $fail';
  }

  @override
  String get mineImportCompleteTitle => '匯入完成';

  @override
  String get mineCategoryManagement => '分類管理';

  @override
  String get mineCategoryManagementSubtitle => '編輯自訂分類';

  @override
  String get mineCategoryMigration => '分類遷移';

  @override
  String get mineCategoryMigrationSubtitle => '將分類資料遷移到其他分類';

  @override
  String get mineRecurringTransactions => '週期帳單';

  @override
  String get mineRecurringTransactionsSubtitle => '管理週期性帳單';

  @override
  String get mineReminderSettings => '記帳提醒';

  @override
  String get mineReminderSettingsSubtitle => '設定每日記帳提醒';

  @override
  String get minePersonalize => '個性裝扮';

  @override
  String get mineDisplayScale => '顯示縮放';

  @override
  String get mineDisplayScaleSubtitle => '調整文字和介面元素大小';

  @override
  String get mineCheckUpdate => '檢測更新';

  @override
  String get mineCheckUpdateSubtitle => '正在檢查最新版本';

  @override
  String get mineUpdateDownload => '下載更新';

  @override
  String get mineFeedback => '問題回饋';

  @override
  String get mineFeedbackSubtitle => '提交問題或建議';

  @override
  String get feedbackChooseType => '選擇回饋類型';

  @override
  String get feedbackBug => 'Bug 回報';

  @override
  String get feedbackQuestion => '使用問題';

  @override
  String get feedbackFeature => '功能建議';

  @override
  String get feedbackBugHint => '回報閃退、錯誤或異常結果';

  @override
  String get feedbackQuestionHint => '詢問現有功能的使用方式';

  @override
  String get feedbackFeatureHint => '提出新功能或改善建議';

  @override
  String get mineHelp => '使用說明';

  @override
  String get helpCenterOpenInBrowser => '在瀏覽器中開啟';

  @override
  String get helpCenterLoadFailed => '載入失敗，請檢查網路';

  @override
  String get helpCenterRetry => '重試';

  @override
  String get mineHelpSubtitle => '查看使用文件和常見問題';

  @override
  String get mineSupportAuthor => '給專案 Star ⭐️';

  @override
  String mineSupportAuthorSubtitle(String count) {
    return '開源免費，已有 $count 人 Star';
  }

  @override
  String get githubStarGuideTitle => '如何給專案 Star';

  @override
  String get githubStarGuideContent => '點擊下方按鈕開啟 GitHub 頁面後，點擊圖中標註的位置即可完成 Star';

  @override
  String get githubStarGuideButton => '前往 GitHub';

  @override
  String get categoryEditTitle => '編輯分類';

  @override
  String get categoryNewTitle => '新建分類';

  @override
  String get categoryDetailTooltip => '分類詳情';

  @override
  String get categoryMigrationTooltip => '分類遷移';

  @override
  String get categoryMigrationTitle => '分類遷移';

  @override
  String get categoryMigrationDescription => '分類遷移說明';

  @override
  String get categoryMigrationDescriptionContent => '• 將指定分類的所有交易記錄遷移到另一個分類\n• 遷移後，原分類的交易資料將全部轉移到目標分類\n• 此操作不可撤銷，請謹慎選擇';

  @override
  String get categoryMigrationTypeLabel => '選擇類型';

  @override
  String get categoryMigrationFromLabel => '遷出分類';

  @override
  String get categoryMigrationFromHint => '選擇要遷出的分類';

  @override
  String get categoryMigrationToLabel => '遷入分類';

  @override
  String get categoryMigrationToHint => '選擇遷入的分類';

  @override
  String get categoryMigrationToHintFirst => '請先選擇遷出分類';

  @override
  String get categoryMigrationStartButton => '開始遷移';

  @override
  String get categoryMigrationCannotTitle => '無法遷移';

  @override
  String get categoryMigrationCannotMessage => '選擇的分類無法進行遷移，請檢查分類狀態。';

  @override
  String get categoryExpenseType => '支出分類';

  @override
  String get categoryIncomeType => '收入分類';

  @override
  String get categoryDefaultTitle => '預設分類';

  @override
  String get categoryNameLabel => '分類名稱';

  @override
  String get categoryNameHint => '請輸入分類名稱';

  @override
  String get categoryNameRequired => '請輸入分類名稱';

  @override
  String get categoryNameTooLong => '分類名稱不能超過10個字';

  @override
  String get categoryNameDuplicate => '分類名稱已存在';

  @override
  String get categoryIconLabel => '分類圖示';

  @override
  String get categoryCustomIconTitle => '自訂圖示';

  @override
  String get categoryCustomIconTapToSelect => '點擊選擇圖片';

  @override
  String get categoryCustomIconTapToChange => '點擊更換圖片';

  @override
  String get categoryCustomIconError => '選擇圖片時出錯';

  @override
  String get categoryCustomIconRequired => '請選擇自訂圖示圖片';

  @override
  String get categoryCustomIconCrop => '裁剪圖示';

  @override
  String get categoryDangerousOperations => '危險操作';

  @override
  String get categoryDeleteTitle => '刪除分類';

  @override
  String get categoryDeleteSubtitle => '刪除後無法復原';

  @override
  String get categorySaveError => '儲存失敗';

  @override
  String categoryUpdated(Object name) {
    return '分類\"$name\"已更新';
  }

  @override
  String categoryCreated(Object name) {
    return '分類\"$name\"已建立';
  }

  @override
  String get categoryCannotDelete => '無法刪除';

  @override
  String categoryCannotDeleteMessage(int count) {
    return '該分類下還有 $count 筆交易記錄，請先處理這些記錄。';
  }

  @override
  String get categoryShare => '分享分類';

  @override
  String get categoryImport => '匯入分類';

  @override
  String get categoryClearUnused => '清空未使用分類';

  @override
  String get categoryClearUnusedTitle => '清空未使用分類';

  @override
  String categoryClearUnusedMessage(int count) {
    return '確定要刪除 $count 個未使用的分類嗎？此操作無法撤銷。';
  }

  @override
  String get categoryClearUnusedListTitle => '將被刪除的分類：';

  @override
  String get categoryClearUnusedEmpty => '沒有未使用的分類';

  @override
  String categoryClearUnusedSuccess(int count) {
    return '已刪除 $count 個分類';
  }

  @override
  String get categoryClearUnusedFailed => '清空失敗';

  @override
  String get categoryShareScopeTitle => '選擇分享範圍';

  @override
  String get categoryShareScopeExpense => '僅支出分類';

  @override
  String get categoryShareScopeIncome => '僅收入分類';

  @override
  String get categoryShareScopeAll => '全部分類';

  @override
  String categoryShareSuccess(Object path) {
    return '已儲存到 $path';
  }

  @override
  String get categoryShareSubject => 'BeeCount 分類配置';

  @override
  String get categoryShareFailed => '分享失敗';

  @override
  String get categoryImportInvalidFile => '請選擇分類包檔案（.zip）';

  @override
  String get categoryImportModeTitle => '選擇匯入模式';

  @override
  String get categoryImportModeMerge => '合併';

  @override
  String get categoryImportModeMergeDesc => '保留現有分類，新增不存在的';

  @override
  String get categoryImportModeOverwrite => '覆蓋';

  @override
  String get categoryImportModeOverwriteDesc => '清空未使用分類後匯入';

  @override
  String get categoryImportSuccess => '匯入成功';

  @override
  String categoryImportSuccessDetail(int imported, int skipped, int icons) {
    return '已匯入 $imported 個分類，跳過 $skipped 個，匯入 $icons 個圖示';
  }

  @override
  String get categoryImportFailed => '匯入失敗';

  @override
  String get categoryDeleteConfirmTitle => '刪除分類';

  @override
  String categoryDeleteConfirmMessage(Object name) {
    return '確定要刪除分類\"$name\"嗎？此操作無法撤銷。';
  }

  @override
  String get categoryDeleteError => '刪除失敗';

  @override
  String categoryDeleted(Object name) {
    return '分類\"$name\"已刪除';
  }

  @override
  String get categoryManageChildren => '管理';

  @override
  String get categorySubCategoryTitle => '二級分類';

  @override
  String get categorySubCategoryDescriptionEnabled => '此分類屬於某個一級分類';

  @override
  String get categorySubCategoryDescriptionDisabled => '此分類為獨立的一級分類';

  @override
  String get categoryParentCategoryTitle => '父分類';

  @override
  String get categoryParentCategoryHint => '請選擇父分類';

  @override
  String get categorySelectParentTitle => '選擇父分類';

  @override
  String categorySubCategoryCreated(Object name) {
    return '已新增二級分類：$name';
  }

  @override
  String get categoryParentRequired => '請選擇父分類';

  @override
  String get categoryParentRequiredTitle => '錯誤';

  @override
  String get categoryExpenseList => '餐飲-交通-購物-娛樂-居家-家庭-通訊-水電-住房-醫療-教育-寵物-運動-數碼-旅行-煙酒-母嬰-美容-維修-社交-學習-汽車-打車-地鐵-外賣-物業-停車-捐贈-送禮-納稅-飲料-服裝-零食-發紅包-水果-遊戲-書-愛人-裝修-日用品-彩票-股票-社保-快遞-工作';

  @override
  String get categoryIncomeList => '工資-理財-收紅包-獎金-報銷-兼職-收禮-利息-退款-投資收益-二手轉賣-社會保障-退稅退費-公積金';

  @override
  String get categoryExpenseDining => '餐飲-早餐-午餐-晚餐-美團外賣-餓了麼外賣-京東外賣-餐廳-美食';

  @override
  String get categoryExpenseSnacks => '零食-餅乾-薯片-糖果-巧克力-堅果';

  @override
  String get categoryExpenseFruit => '水果-蘋果-香蕉-橙子-葡萄-西瓜-其他水果';

  @override
  String get categoryExpenseBeverage => '飲品-奶茶-咖啡-果汁-汽水-礦泉水';

  @override
  String get categoryExpensePastry => '糕點-蛋糕-麵包-甜點-曲奇';

  @override
  String get categoryExpenseCooking => '做飯食材-蔬菜-肉類-水產-調料-糧油';

  @override
  String get categoryExpenseShopping => '購物-服裝-鞋帽-包包-配飾-日用百貨';

  @override
  String get categoryExpensePets => '寵物-寵物食品-寵物用品-寵物醫療-寵物美容';

  @override
  String get categoryExpenseTransport => '交通-地鐵-公交-出租車-網約車-停車費-加油';

  @override
  String get categoryExpenseCar => '汽車-汽車保養-汽車維修-汽車保險-洗車-違章罰款';

  @override
  String get categoryExpenseClothing => '服飾-上衣-褲子-裙子-鞋子-服飾配件';

  @override
  String get categoryExpenseDailyGoods => '日用品-洗護用品-紙品-清潔用品-廚房用品';

  @override
  String get categoryExpenseEducation => '教育-學費-培訓費-書籍-文具-辦公用品';

  @override
  String get categoryExpenseInvestLoss => '投資虧損-股票虧損-基金虧損-其他投資虧損';

  @override
  String get categoryExpenseEntertainment => '娛樂-電影-KTV-遊樂場-酒吧-其他娛樂';

  @override
  String get categoryExpenseGame => '遊戲-遊戲儲值-遊戲裝備-遊戲會員';

  @override
  String get categoryExpenseHealthProducts => '保健品-維生素-保健食品-營養品';

  @override
  String get categoryExpenseSubscription => '訂閱服務-視頻會員-音樂會員-雲端儲存-其他訂閱';

  @override
  String get categoryExpenseSports => '運動-健身房-運動裝備-運動課程-戶外活動';

  @override
  String get categoryExpenseHousing => '住房-房租-物業費-房貸-裝修';

  @override
  String get categoryExpenseHome => '居家-傢俱-家電-裝飾品-床上用品';

  @override
  String get categoryExpenseBeauty => '美容-護膚品-化妝品-美容美髮-美甲';

  @override
  String get categoryIncomeSalary => '工資-基本工資-績效獎金-年終獎-加班費';

  @override
  String get categoryIncomeInvestment => '理財-基金收益-股票分紅-理財產品-其他理財';

  @override
  String get categoryIncomeRedPacket => '紅包-節日紅包-生日紅包-隨禮回禮';

  @override
  String get categoryIncomeBonus => '獎金-年度獎金-季度獎-項目獎金-其他獎金';

  @override
  String get categoryIncomeReimbursement => '報銷-差旅報銷-餐費報銷-其他報銷';

  @override
  String get categoryIncomePartTime => '兼職-兼職收入-外快';

  @override
  String get categoryIncomeGift => '禮金-結婚禮金-生日禮金-其他禮金';

  @override
  String get categoryIncomeInterest => '利息-銀行利息-其他利息';

  @override
  String get categoryIncomeRefund => '退款-購物退款-服務退款-其他退款';

  @override
  String get categoryIncomeInvestIncome => '投資收益-股票收益-基金投資-其他投資收益';

  @override
  String get categoryIncomeSecondHand => '二手交易-閒置物品-二手商品';

  @override
  String get categoryIncomeSocialBenefit => '社會福利-失業保險-生育津貼-其他補貼';

  @override
  String get categoryIncomeTaxRefund => '退稅-個稅退稅-其他退費';

  @override
  String get categoryIncomeProvidentFund => '公積金-公積金提取-公積金利息';

  @override
  String get personalizeTitle => '主題色';

  @override
  String get personalizeSubtitle => '選擇或自訂應用主題色';

  @override
  String get personalizeCustomColor => '選擇自訂顏色';

  @override
  String get personalizeCustomTitle => '自訂';

  @override
  String personalizeHue(Object value) {
    return '色相 ($value°)';
  }

  @override
  String personalizeSaturation(Object value) {
    return '飽和度 ($value%)';
  }

  @override
  String personalizeBrightness(Object value) {
    return '亮度 ($value%)';
  }

  @override
  String get personalizeSelectColor => '選擇此顏色';

  @override
  String get appearanceThemeMode => '外觀模式';

  @override
  String get appearanceSystemPalette => '跟隨系統配色';

  @override
  String get appearanceSystemPaletteDescription => '背景和選取狀態使用 Android 系統配色，保留主題色和收支顏色';

  @override
  String get appearanceThemeModeSystem => '跟隨系統';

  @override
  String get appearanceThemeModeLight => '亮色模式';

  @override
  String get appearanceThemeModeDark => '暗黑模式';

  @override
  String get appearanceDarkModePattern => '暗黑模式頂部圖案';

  @override
  String get appearancePatternNone => '無';

  @override
  String get appearancePatternIcons => '圖標平鋪';

  @override
  String get appearancePatternParticles => '粒子星星';

  @override
  String get appearancePatternHoneycomb => '蜂巢六邊形';

  @override
  String get appearanceAmountFormat => '餘額顯示格式';

  @override
  String get appearanceAmountFormatFull => '完整金額';

  @override
  String get appearanceAmountFormatFullDesc => '顯示完整金額，如 123,456.78';

  @override
  String get appearanceAmountFormatCompact => '簡潔顯示';

  @override
  String get appearanceAmountFormatCompactDesc => '大金額縮寫，如 12.3萬（僅對帳戶餘額生效）';

  @override
  String get appearanceSkinAnimation => '面板動效';

  @override
  String get appearanceSkinAnimationDesc => '關閉後動態面板停在靜止畫面，更省電';

  @override
  String get appearanceShowTransactionTime => '顯示交易時間';

  @override
  String get appearanceShowTransactionTimeDesc => '在帳單列表顯示既有的交易時間';

  @override
  String get appearanceNoteDisplay => '備註顯示方式';

  @override
  String get appearanceNoteDisplayCategory => '分類優先';

  @override
  String get appearanceNoteDisplayCategoryDesc => '顯示分類名,備註以括號附在後面';

  @override
  String get appearanceNoteDisplayNote => '備註優先';

  @override
  String get appearanceNoteDisplayNoteDesc => '有備註時顯示備註,無備註時顯示分類名';

  @override
  String get appearanceNoteHistory => '歷史備註';

  @override
  String get appearanceNoteHistoryScope => '顯示範圍';

  @override
  String get appearanceNoteHistoryScopeAllCategories => '全部分類';

  @override
  String get appearanceNoteHistoryScopeCurrentCategory => '目前分類';

  @override
  String get appearanceNoteHistorySort => '排序方式';

  @override
  String get appearanceNoteHistorySortFrequency => '使用頻次';

  @override
  String get appearanceNoteHistorySortRecent => '最近使用';

  @override
  String get appearanceNoteHistoryLimit => '顯示數量';

  @override
  String get appearanceNoteHistoryLimitHint => '可設定 1 至 100 筆';

  @override
  String get appearanceNoteHistoryLimitInvalid => '請輸入 1 至 100 的整數';

  @override
  String get appearanceColorScheme => '收支顏色方案';

  @override
  String get appearanceColorSchemeOn => '紅色收入 · 綠色支出';

  @override
  String get appearanceColorSchemeOff => '紅色支出 · 綠色收入';

  @override
  String get appearanceColorSchemeOnDesc => '紅色表示收入，綠色表示支出';

  @override
  String get appearanceColorSchemeOffDesc => '紅色表示支出，綠色表示收入';

  @override
  String fontSettingsCurrentScale(Object scale) {
    return '當前縮放：x$scale';
  }

  @override
  String get fontSettingsPreview => '即時預覽';

  @override
  String get fontSettingsPreviewText => '今天吃飯花了 23.50 元，記一筆；\n本月已記帳 45 天，共 320 條記錄；\n堅持就是勝利！';

  @override
  String fontSettingsCurrentLevel(Object level, Object scale) {
    return '當前檔位：$level  (倍率 x$scale)';
  }

  @override
  String get fontSettingsQuickLevel => '快速檔位';

  @override
  String get fontSettingsCustomAdjust => '自訂調整';

  @override
  String get fontSettingsDescription => '說明：此設定確保所有裝置在1.0倍時顯示效果一致，裝置差異已自動補償；調整數值可在一致基礎上進行個性化縮放。';

  @override
  String get fontSettingsExtraSmall => '極小';

  @override
  String get fontSettingsVerySmall => '很小';

  @override
  String get fontSettingsSmall => '較小';

  @override
  String get fontSettingsStandard => '標準';

  @override
  String get fontSettingsLarge => '較大';

  @override
  String get fontSettingsBig => '大';

  @override
  String get fontSettingsVeryBig => '很大';

  @override
  String get fontSettingsExtraBig => '極大';

  @override
  String get fontSettingsMoreStyles => '更多風格';

  @override
  String get fontSettingsPageTitle => '頁面標題';

  @override
  String get fontSettingsBlockTitle => '區塊標題';

  @override
  String get fontSettingsBodyExample => '正文範例';

  @override
  String get fontSettingsLabelExample => '標籤說明';

  @override
  String get fontSettingsStrongNumber => '強調數字';

  @override
  String get fontSettingsListTitle => '清單項標題';

  @override
  String get fontSettingsListSubtitle => '輔助說明文字';

  @override
  String get fontSettingsScreenInfo => '螢幕適配資訊';

  @override
  String get fontSettingsScreenDensity => '螢幕密度';

  @override
  String get fontSettingsScreenWidth => '螢幕寬度';

  @override
  String get fontSettingsDeviceScale => '裝置縮放';

  @override
  String get fontSettingsUserScale => '使用者縮放';

  @override
  String get fontSettingsFinalScale => '最終縮放';

  @override
  String get fontSettingsBaseDevice => '基準裝置';

  @override
  String get fontSettingsRecommendedScale => '建議縮放';

  @override
  String get fontSettingsYes => '是';

  @override
  String get fontSettingsNo => '否';

  @override
  String get fontSettingsScaleExample => '此方框和間距會根據裝置自動縮放';

  @override
  String get fontSettingsPreciseAdjust => '精確調整';

  @override
  String get fontSettingsResetTo1x => '重設到1.0x';

  @override
  String get fontSettingsAdaptBase => '適配基準';

  @override
  String get reminderTitle => '記帳提醒';

  @override
  String get reminderSubtitle => '設定每日記帳提醒時間';

  @override
  String get reminderDailyTitle => '每日記帳提醒';

  @override
  String get reminderDailySubtitle => '開啟後將在指定時間提醒您記帳';

  @override
  String get reminderDailyBody => '別忘了記錄今天的收支哦 💰';

  @override
  String get reminderTimeTitle => '提醒時間';

  @override
  String get commonSelectTime => '選擇時間';

  @override
  String get reminderTestNotification => '發送測試通知';

  @override
  String get reminderTestSent => '測試通知已發送';

  @override
  String get reminderTestTitle => '測試通知';

  @override
  String get reminderTestBody => '這是一條測試通知，點擊檢視效果';

  @override
  String get reminderCheckBattery => '檢查電池最佳化狀態';

  @override
  String get reminderBatteryStatus => '電池最佳化狀態';

  @override
  String reminderManufacturer(Object value) {
    return '裝置製造商: $value';
  }

  @override
  String reminderModel(Object value) {
    return '裝置型號: $value';
  }

  @override
  String reminderAndroidVersion(Object value) {
    return 'Android版本: $value';
  }

  @override
  String get reminderBatteryIgnored => '電池最佳化狀態: 已忽略 ✅';

  @override
  String get reminderBatteryNotIgnored => '電池最佳化狀態: 未忽略 ⚠️';

  @override
  String get reminderBatteryAdvice => '建議關閉電池最佳化以確保通知正常工作';

  @override
  String get reminderCheckChannel => '檢查通知頻道設定';

  @override
  String get reminderChannelStatus => '通知頻道狀態';

  @override
  String get reminderChannelEnabled => '頻道啟用: 是 ✅';

  @override
  String get reminderChannelDisabled => '頻道啟用: 否 ❌';

  @override
  String reminderChannelImportance(Object value) {
    return '重要性: $value';
  }

  @override
  String get reminderChannelSoundOn => '聲音: 開啟 🔊';

  @override
  String get reminderChannelSoundOff => '聲音: 關閉 🔇';

  @override
  String get reminderChannelVibrationOn => '震動: 開啟 📳';

  @override
  String get reminderChannelVibrationOff => '震動: 關閉';

  @override
  String get reminderChannelDndBypass => '勿擾模式: 可繞過';

  @override
  String get reminderChannelDndNoBypass => '勿擾模式: 不可繞過';

  @override
  String get reminderChannelAdvice => '⚠️ 建議設定：';

  @override
  String get reminderChannelAdviceImportance => '• 重要性：緊急或高';

  @override
  String get reminderChannelAdviceSound => '• 開啟聲音和震動';

  @override
  String get reminderChannelAdviceBanner => '• 允許橫幅通知';

  @override
  String get reminderChannelAdviceXiaomi => '• 小米手機需單獨設定每個頻道';

  @override
  String get reminderChannelGood => '✅ 通知頻道設定良好';

  @override
  String get reminderOpenAppSettings => '開啟應用程式設定';

  @override
  String get reminderAppSettingsMessage => '請在設定中允許通知、關閉電池最佳化';

  @override
  String get reminderDescription => '提示：開啟記帳提醒後，系統會在每天指定時間發送通知提醒您記錄收支。';

  @override
  String get reminderIOSInstructions => '🍎 iOS通知設定：\n• 設定 > 通知 > 蜜蜂記帳\n• 開啟\"允許通知\"\n• 設定通知樣式：橫幅或提醒\n• 開啟聲音和震動\n\n⚠️ 重要提示：\n• iOS本地通知依賴應用程序進程\n• 請勿在任務管理器中划掉應用\n• 應用在後台或前台時通知正常\n• 完全關閉應用會導致通知失效\n\n💡 使用建議：\n• 日常使用後直接按Home鍵退出\n• iOS會自動管理後台應用\n• 保持應用在後台即可收到提醒';

  @override
  String get reminderAndroidInstructions => '如果通知無法正常工作，請檢查：\n• 已允許應用程式發送通知\n• 關閉應用程式的電池最佳化/省電模式\n• 允許應用程式在背景執行和自啟動\n• Android 12+需要精確鬧鐘權限\n\n📱 小米手機特殊設定：\n• 設定 > 應用程式管理 > 蜜蜂記帳 > 通知管理\n• 點擊\"記帳提醒\"頻道\n• 設定重要性為\"緊急\"或\"高\"\n• 開啟\"橫幅通知\"、\"聲音\"、\"震動\"\n• 安全中心 > 應用程式管理 > 權限 > 自啟動\n\n🔒 鎖定背景方法：\n• 最近任務中找到蜜蜂記帳\n• 向下拉動應用程式卡片顯示鎖定圖示\n• 點擊鎖定圖示防止被清理';

  @override
  String get categoryDetailLoadFailed => '載入失敗';

  @override
  String get categoryDetailSummaryTitle => '分類匯總';

  @override
  String get categoryDetailTotalCount => '總筆數';

  @override
  String get categoryDetailTotalAmount => '總金額';

  @override
  String get categoryDetailAverageAmount => '平均金額';

  @override
  String get categoryDetailSortTitle => '排序';

  @override
  String get categoryDetailSortTimeDesc => '時間↓';

  @override
  String get categoryDetailSortTimeAsc => '時間↑';

  @override
  String get categoryDetailSortAmountDesc => '金額↓';

  @override
  String get categoryDetailSortAmountAsc => '金額↑';

  @override
  String get categoryDetailNoTransactions => '暫無交易記錄';

  @override
  String get categoryDetailNoTransactionsSubtext => '該分類下還沒有任何交易記錄';

  @override
  String get categoryDetailDeleteFailed => '刪除失敗';

  @override
  String get categoryMigrationConfirmTitle => '確認遷移';

  @override
  String categoryMigrationConfirmMessage(Object count, Object fromName, Object toName) {
    return '確定要將「$fromName」的 $count 筆交易遷移到「$toName」嗎？\n\n此操作不可撤銷！';
  }

  @override
  String get categoryMigrationConfirmOk => '確認遷移';

  @override
  String get categoryMigrationCompleteTitle => '遷移完成';

  @override
  String categoryMigrationCompleteMessage(Object count, Object fromName, Object toName) {
    return '成功將 $count 筆交易從「$fromName」遷移到「$toName」。';
  }

  @override
  String get categoryMigrationFailedTitle => '遷移失敗';

  @override
  String categoryMigrationFailedMessage(Object error) {
    return '遷移過程中發生錯誤：$error';
  }

  @override
  String categoryMigrationTransactionLabel(int count) {
    return '$count筆';
  }

  @override
  String get mineImportCompleteAllSuccess => '全部成功';

  @override
  String get mineCheckUpdateDetecting => '檢測更新中...';

  @override
  String get mineCheckUpdateSubtitleDetecting => '正在檢查最新版本';

  @override
  String get mineUpdateDownloadTitle => '下載更新';

  @override
  String get cloudTest => '測試';

  @override
  String get cloudSwitched => '已切換';

  @override
  String get cloudSwitchFailed => '切換失敗';

  @override
  String get cloudSupabaseUrlLabel => 'Supabase URL';

  @override
  String get cloudSupabaseUrlHint => 'https://xxx.supabase.co';

  @override
  String get cloudAnonKeyLabel => 'Anon Key';

  @override
  String get cloudSelectServiceType => '選擇雲端服務類型';

  @override
  String get cloudMultiDeviceWarningTitle => '多裝置使用提醒';

  @override
  String get cloudMultiDeviceWarningMessage => '換裝置前記得先上傳，到新裝置後先下載再記帳。不要同時在兩台裝置上記同一個帳本。點擊查看詳情 →';

  @override
  String get cloudWebdavUrlLabel => 'WebDAV 伺服器地址';

  @override
  String get cloudWebdavUrlHint => 'https://dav.jianguoyun.com/dav/';

  @override
  String get cloudWebdavUsernameLabel => '使用者名稱';

  @override
  String get cloudWebdavPasswordLabel => '密碼';

  @override
  String get cloudWebdavPathHint => '/BeeCount';

  @override
  String get cloudS3EndpointLabel => '端點地址';

  @override
  String get cloudS3EndpointHint => 's3.amazonaws.com 或自訂端點';

  @override
  String get cloudS3RegionLabel => '區域';

  @override
  String get cloudS3RegionHint => 'us-east-1（留空自動）';

  @override
  String get cloudS3AccessKeyLabel => 'Access Key';

  @override
  String get cloudS3AccessKeyHint => '您的 Access Key ID';

  @override
  String get cloudS3SecretKeyLabel => 'Secret Key';

  @override
  String get cloudS3SecretKeyHint => '您的 Secret Access Key';

  @override
  String get cloudS3BucketLabel => '儲存桶名稱';

  @override
  String get cloudS3BucketHint => 'beecount-data';

  @override
  String get cloudS3UseSSLLabel => '使用 HTTPS';

  @override
  String get cloudS3PortLabel => '連接埠（選填）';

  @override
  String get cloudS3PortHint => '留空使用預設連接埠';

  @override
  String get cloudSupabaseBucketLabel => 'Storage Bucket 名稱';

  @override
  String get cloudSupabaseBucketHint => '留空使用預設值 beecount-backups';

  @override
  String get authRememberAccount => '記住帳號密碼';

  @override
  String get authRememberAccountHint => '下次登入時自動填入（僅Supabase）';

  @override
  String get cloudConfigSaved => '設定已儲存';

  @override
  String get cloudTestSuccess => '連接測試成功！';

  @override
  String get cloudTestFailed => '連接測試失敗，請檢查設定是否正確。';

  @override
  String get cloudTestError => '測試失敗';

  @override
  String get authLogin => '登入';

  @override
  String get authEmail => '電子郵件';

  @override
  String get authPassword => '密碼';

  @override
  String get authInvalidEmail => '請輸入有效的電子郵件地址';

  @override
  String get authNoAccountYet => '還沒有帳號？';

  @override
  String get authViewRegisterGuide => '查看註冊指引';

  @override
  String get authErrorInvalidCredentials => '電子郵件或密碼不正確。';

  @override
  String get authErrorEmailNotConfirmed => '電子郵件未驗證，請先到電子郵件完成驗證再登入。';

  @override
  String get authErrorRateLimit => '操作過於頻繁，請稍後再試。';

  @override
  String get authErrorNetworkIssue => '網路異常，請檢查網路後重試。';

  @override
  String get authErrorLoginFailed => '登入失敗，請稍後再試。';

  @override
  String get authErrorEmailInvalid => '電子郵件地址無效，請檢查是否拼寫有誤。';

  @override
  String get authErrorWeakPassword => '密碼過於簡單，請包含字母和數字，長度至少 6 位。';

  @override
  String get importSelectCsvFile => '請選擇檔案進行匯入（支援 CSV/TSV/XLSX 格式）';

  @override
  String get exportTitle => '匯出';

  @override
  String get exportDescription => '將所選帳本的帳單匯出為 CSV。';

  @override
  String get exportDateRange => '時間範圍';

  @override
  String get exportAllDates => '全部時間';

  @override
  String get exportThisMonth => '本月';

  @override
  String get exportLastMonth => '上月';

  @override
  String get exportCustomDates => '自訂';

  @override
  String get exportCustomDateRangeTitle => '自訂時間範圍';

  @override
  String get exportCountingTransactions => '正在統計帳單…';

  @override
  String get exportRetryCount => '重試';

  @override
  String get exportCountFailed => '無法統計帳單筆數。';

  @override
  String get exportEmptyRange => '該時間範圍內沒有帳單，CSV 將保留表頭。';

  @override
  String exportCountedButton(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '匯出 $countString 筆';
  }

  @override
  String exportCountedShareButton(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '匯出並分享 $countString 筆';
  }

  @override
  String get exportButtonIOS => '匯出並分享';

  @override
  String get exportButtonAndroid => '匯出資料';

  @override
  String exportSavedTo(String path) {
    return '已儲存到：$path';
  }

  @override
  String get exportCsvHeaderType => '類型';

  @override
  String get exportCsvHeaderCategory => '分類';

  @override
  String get exportCsvHeaderSubCategory => '二級分類';

  @override
  String get exportCsvHeaderAmount => '金額';

  @override
  String get exportCsvHeaderAccount => '帳戶';

  @override
  String get exportCsvHeaderFromAccount => '轉出帳戶';

  @override
  String get exportCsvHeaderToAccount => '轉入帳戶';

  @override
  String get exportCsvHeaderNote => '備註';

  @override
  String get exportCsvHeaderTime => '時間';

  @override
  String get exportCsvHeaderTags => '標籤';

  @override
  String get exportCsvHeaderAttachments => '附件';

  @override
  String get exportShareText => 'BeeCount 匯出檔案';

  @override
  String get exportSuccessTitle => '匯出成功';

  @override
  String exportSuccessMessageIOS(String path) {
    return '已儲存並可在分享歷史中找到：\n$path';
  }

  @override
  String exportSuccessMessageAndroid(String path) {
    return '已儲存到：\n$path';
  }

  @override
  String get exportFailedTitle => '匯出失敗';

  @override
  String get exportTypeIncome => '收入';

  @override
  String get exportTypeExpense => '支出';

  @override
  String get exportTypeTransfer => '轉帳';

  @override
  String get personalizeThemeHoney => '蜜蜂黃';

  @override
  String get personalizeThemeOrange => '火焰橙';

  @override
  String get personalizeThemeGreen => '琉璃綠';

  @override
  String get personalizeThemePurple => '青蓮紫';

  @override
  String get personalizeThemePink => '櫻緋紅';

  @override
  String get personalizeThemeBlue => '晴空藍';

  @override
  String get personalizeThemeMint => '林間月';

  @override
  String get personalizeThemeSand => '黃昏沙丘';

  @override
  String get personalizeThemeLavender => '雪與松';

  @override
  String get personalizeThemeSky => '迷霧仙境';

  @override
  String get personalizeThemeWarmOrange => '暖陽橘';

  @override
  String get personalizeThemeMintGreen => '薄荷青';

  @override
  String get personalizeThemeRoseGold => '玫瑰金';

  @override
  String get personalizeThemeDeepBlue => '深海藍';

  @override
  String get personalizeThemeMapleRed => '楓葉紅';

  @override
  String get personalizeThemeEmerald => '翡翠綠';

  @override
  String get personalizeThemeLavenderPurple => '薰衣草';

  @override
  String get personalizeThemeAmber => '琥珀黃';

  @override
  String get personalizeThemeRouge => '胭脂紅';

  @override
  String get personalizeThemeIndigo => '靛青藍';

  @override
  String get personalizeThemeOlive => '橄欖綠';

  @override
  String get personalizeThemeCoral => '珊瑚粉';

  @override
  String get personalizeThemeDarkGreen => '墨綠色';

  @override
  String get personalizeThemeViolet => '紫羅蘭';

  @override
  String get personalizeThemeSunset => '日落橙';

  @override
  String get personalizeThemePeacock => '孔雀藍';

  @override
  String get personalizeThemeLime => '檸檬綠';

  @override
  String get analyticsMonthlyAvg => '月均';

  @override
  String get analyticsDailyAvg => '日均';

  @override
  String get analyticsOverallAvg => '平均值';

  @override
  String get analyticsTotalIncome => '總收入： ';

  @override
  String get analyticsTotalExpense => '總支出： ';

  @override
  String get analyticsBalance => '結餘： ';

  @override
  String analyticsAvgIncome(String avgLabel) {
    return '$avgLabel收入： ';
  }

  @override
  String analyticsAvgExpense(String avgLabel) {
    return '$avgLabel支出： ';
  }

  @override
  String get analyticsExpense => '支出';

  @override
  String get analyticsIncome => '收入';

  @override
  String analyticsTotal(String type) {
    return '總$type： ';
  }

  @override
  String analyticsAverage(String avgLabel) {
    return '$avgLabel： ';
  }

  @override
  String get updateCheckTitle => '檢查更新';

  @override
  String updateNewVersionTitle(String version) {
    return '發現新版本 $version';
  }

  @override
  String get updateNoApkFound => '未找到APK下載連結';

  @override
  String get updateAlreadyLatest => '當前已是最新版本';

  @override
  String get updateCheckFailed => '檢查更新失敗';

  @override
  String get updatePermissionDenied => '權限被拒絕';

  @override
  String get updateUserCancelled => '使用者取消';

  @override
  String get updateDownloadTitle => '下載更新';

  @override
  String updateDownloading(String percent) {
    return '下載中: $percent%';
  }

  @override
  String get updateDownloadBackgroundHint => '可以將應用程式切換到背景，下載會繼續進行';

  @override
  String get updateCancelButton => '取消';

  @override
  String get updateBackgroundDownload => '背景下載';

  @override
  String get updateLaterButton => '稍後';

  @override
  String get updateDownloadButton => '下載';

  @override
  String get updateInstallingCachedApk => '正在安裝快取的APK';

  @override
  String get updateDownloadComplete => '下載完成';

  @override
  String get updateInstallStarted => '下載完成，安裝程式已啟動';

  @override
  String get updateInstallFailed => '安裝失敗';

  @override
  String get updateDownloadFailed => '下載失敗';

  @override
  String get updateInstallNow => '立即安裝';

  @override
  String get updateNotificationPermissionTitle => '通知權限被拒絕';

  @override
  String get updateCheckFailedTitle => '檢測更新失敗';

  @override
  String get updateDownloadFailedTitle => '下載失敗';

  @override
  String get updateGoToGitHub => '前往GitHub';

  @override
  String get updateCannotOpenLink => '無法開啟連結';

  @override
  String get updateNoLocalApkTitle => '未找到更新包';

  @override
  String get updateInstallPackageTitle => '安裝更新包';

  @override
  String get updateMultiplePackagesTitle => '找到多個更新包';

  @override
  String get updateSearchFailedTitle => '查找失敗';

  @override
  String get updateFoundCachedPackageTitle => '發現已下載的更新包';

  @override
  String get updateIgnoreButton => '忽略';

  @override
  String get updateInstallFailedTitle => '安裝失敗';

  @override
  String get updateInstallFailedMessage => '無法啟動APK安裝程式，請檢查檔案權限。';

  @override
  String get updateErrorTitle => '錯誤';

  @override
  String get updateCheckingPermissions => '檢查權限...';

  @override
  String get updateCheckingCache => '檢查本地快取...';

  @override
  String get updatePreparingDownload => '準備下載...';

  @override
  String get updateUserCancelledDownload => '使用者取消下載';

  @override
  String get updateStartingInstaller => '正在啟動安裝...';

  @override
  String get updateInstallerStarted => '安裝程式已啟動';

  @override
  String get updateInstallationFailed => '安裝失敗';

  @override
  String get updateDownloadCompleted => '下載完成';

  @override
  String get updateDownloadCompletedManual => '下載完成，可以手動安裝';

  @override
  String get updateDownloadCompletedDialog => '下載完成，請手動安裝（彈窗異常）';

  @override
  String get updateDownloadCompletedContext => '下載完成，請手動安裝';

  @override
  String get updateDownloadFailedGeneric => '下載失敗';

  @override
  String get updateCheckingUpdate => '正在檢查更新...';

  @override
  String get updateCurrentLatestVersion => '當前已是最新版本';

  @override
  String get updateCheckFailedGeneric => '檢查更新失敗';

  @override
  String updateDownloadProgress(String percent) {
    return '下載中: $percent%';
  }

  @override
  String updateCheckingUpdateError(String error) {
    return '檢查更新失敗: $error';
  }

  @override
  String get updateNoLocalApkFoundMessage => '沒有找到已下載的更新包檔案。\n\n請先透過\"檢查更新\"下載新版本。';

  @override
  String updateInstallPackageFoundMessage(String fileName, String fileSize, String time) {
    return '找到更新包：\n\n檔案名：$fileName\n大小：${fileSize}MB\n下載時間：$time\n\n是否立即安裝？';
  }

  @override
  String updateMultiplePackagesFoundMessage(int count, String path) {
    return '找到 $count 個更新包檔案。\n\n建議使用最新下載的版本，或手動到檔案管理器中安裝。\n\n檔案位置：$path';
  }

  @override
  String updateSearchLocalApkError(String error) {
    return '查找本地更新包時發生錯誤：$error';
  }

  @override
  String updateCachedPackageFoundMessage(String fileName, String fileSize) {
    return '檢測到之前下載的更新包：\n\n檔案名：$fileName\n大小：${fileSize}MB\n\n是否立即安裝？';
  }

  @override
  String updateReadCachedPackageError(String error) {
    return '讀取快取更新包失敗：$error';
  }

  @override
  String get updateOk => '知道了';

  @override
  String get updateCannotOpenLinkTitle => '無法開啟連結';

  @override
  String get updateCachedVersionTitle => '發現已下載版本';

  @override
  String get updateCachedVersionMessage => '已找到之前下載的安裝包...點擊\\\"確定\\\"立即安裝，點擊\\\"取消\\\"關閉...';

  @override
  String get updateConfirmDownload => '立即下載並安裝';

  @override
  String get updateDownloadCompleteTitle => '下載完成';

  @override
  String get updateInstallConfirmMessage => '新版本已下載完成，是否立即安裝？';

  @override
  String get updateMirrorSelectTitle => '選擇下載加速器';

  @override
  String get updateMirrorSelectHint => '如果下載緩慢，可以選擇一個加速映像。點擊「測速」檢測各映像延遲。';

  @override
  String get updateMirrorTestButton => '測速';

  @override
  String updateMirrorTesting(int completed, int total) {
    return '正在測試 $completed/$total...';
  }

  @override
  String get updateMirrorDirectHint => '適合網路暢通的使用者';

  @override
  String updateDownloadMirror(String mirror) {
    return '下載源: $mirror';
  }

  @override
  String get updateMirrorSettingTitle => '下載加速器';

  @override
  String get updateNotificationPermissionGuideText => '下載進度通知被關閉，但不影響下載功能。如需檢視進度：';

  @override
  String get updateNotificationGuideStep1 => '進入系統設定 > 應用程式管理';

  @override
  String get updateNotificationGuideStep2 => '找到\\\"蜜蜂記帳\\\"應用程式';

  @override
  String get updateNotificationGuideStep3 => '開啟通知權限';

  @override
  String get updateNotificationGuideInfo => '即使不開啟通知，下載也會在背景正常進行';

  @override
  String get currencyCNY => '人民幣';

  @override
  String get currencyUSD => '美元';

  @override
  String get currencyEUR => '歐元';

  @override
  String get currencyJPY => '日元';

  @override
  String get currencyHKD => '港幣';

  @override
  String get currencyTWD => '新台幣';

  @override
  String get currencyGBP => '英鎊';

  @override
  String get currencyAUD => '澳元';

  @override
  String get currencyCAD => '加元';

  @override
  String get currencyKRW => '韓元';

  @override
  String get currencySGD => '新加坡元';

  @override
  String get currencyMYR => '馬來西亞令吉';

  @override
  String get currencyTHB => '泰銖';

  @override
  String get currencyIDR => '印尼盾';

  @override
  String get currencyPHP => '菲律賓披索';

  @override
  String get currencyVND => '越南盾';

  @override
  String get currencyINR => '印度盧比';

  @override
  String get currencyRUB => '俄羅斯盧布';

  @override
  String get currencyBYN => '白俄羅斯盧布';

  @override
  String get currencyNZD => '紐西蘭元';

  @override
  String get currencyCHF => '瑞士法郎';

  @override
  String get currencySEK => '瑞典克朗';

  @override
  String get currencyNOK => '挪威克朗';

  @override
  String get currencyDKK => '丹麥克朗';

  @override
  String get currencyBRL => '巴西雷亞爾';

  @override
  String get currencyMXN => '墨西哥披索';

  @override
  String get currencyTRY => '土耳其里拉';

  @override
  String get currencyZAR => '南非蘭特';

  @override
  String get currencyAED => '阿聯酋迪拉姆';

  @override
  String get currencySAR => '沙烏地里亞爾';

  @override
  String get currencyPLN => '波蘭茲羅提';

  @override
  String get currencyCZK => '捷克克朗';

  @override
  String get currencyHUF => '匈牙利福林';

  @override
  String get currencyARS => '阿根廷披索';

  @override
  String get currencyCLP => '智利披索';

  @override
  String get currencyCOP => '哥倫比亞披索';

  @override
  String get currencyPEN => '秘魯索爾';

  @override
  String get currencyEGP => '埃及鎊';

  @override
  String get currencyNGN => '奈及利亞奈拉';

  @override
  String get currencyKZT => '哈薩克坦吉';

  @override
  String get currencyUAH => '烏克蘭格里夫納';

  @override
  String get currencyILS => '以色列新謝克爾';

  @override
  String get currencyPKR => '巴基斯坦盧比';

  @override
  String get currencyBDT => '孟加拉塔卡';

  @override
  String get currencyLKR => '斯里蘭卡盧比';

  @override
  String get currencyMMK => '緬甸元';

  @override
  String get webdavConfiguredTitle => 'WebDAV 雲服務已設定';

  @override
  String get webdavConfiguredMessage => 'WebDAV 雲服務使用設定時提供的憑證，無需額外登入。';

  @override
  String get recurringTransactionTitle => '週期帳單';

  @override
  String get recurringTransactionAdd => '新增週期帳單';

  @override
  String get recurringTransactionEdit => '編輯週期帳單';

  @override
  String get recurringTransactionFrequency => '週期頻率';

  @override
  String get recurringTransactionDaily => '每天';

  @override
  String get recurringTransactionWeekly => '每週';

  @override
  String get recurringTransactionMonthly => '每月';

  @override
  String get recurringTransactionYearly => '每年';

  @override
  String get recurringTransactionInterval => '間隔';

  @override
  String get recurringTransactionDayOfMonth => '每月第幾天';

  @override
  String get recurringTransactionStartDate => '開始日期';

  @override
  String get recurringTransactionEndDate => '結束日期';

  @override
  String get recurringTransactionNoEndDate => '永久週期';

  @override
  String get recurringTransactionDeleteConfirm => '確定要刪除這個週期帳單嗎？';

  @override
  String get recurringTransactionEmpty => '暫無週期帳單';

  @override
  String get recurringTransactionEmptyHint => '點擊右上角 + 按鈕新增';

  @override
  String recurringTransactionEveryNDays(int n) {
    return '每 $n 天';
  }

  @override
  String recurringTransactionEveryNWeeks(int n) {
    return '每 $n 週';
  }

  @override
  String recurringTransactionEveryNMonths(int n) {
    return '每 $n 個月';
  }

  @override
  String recurringTransactionEveryNYears(int n) {
    return '每 $n 年';
  }

  @override
  String get recurringTransactionUsageTitle => '使用說明';

  @override
  String get recurringTransactionUsageContent => '週期記帳會在每次冷啟動進入 App 時自動掃描並產生帳單。設定日期後，系統會在該日期之後的冷啟動時建立對應帳單。例如：設定 11 月 27 日，則會在 11 月 27 日之後的首次啟動時自動記帳。';

  @override
  String get ledgerSelectTitle => '選擇帳本';

  @override
  String get ledgerSelect => '選擇帳本';

  @override
  String get syncNotConfiguredMessage => '未設定雲端';

  @override
  String get syncNotLoggedInMessage => '未登入';

  @override
  String get syncCloudBackupCorruptedMessage => '雲端備份內容無法解析，可能是早期版本編碼問題造成的損壞。請點擊\\\"上傳當前帳本到雲端\\\"覆蓋修復。';

  @override
  String get syncNoCloudBackupMessage => '雲端暫無備份';

  @override
  String get syncAccessDeniedMessage => '403 拒絕存取（檢查 storage RLS 策略與路徑）';

  @override
  String get cloudTestConnection => '測試連線';

  @override
  String get cloudLocalStorageTitle => '本機儲存';

  @override
  String get cloudLocalStorageSubtitle => '資料僅儲存在本機裝置';

  @override
  String get cloudCustomSupabaseTitle => '自訂 Supabase';

  @override
  String get cloudCustomSupabaseSubtitle => '點擊設定自建Supabase服務';

  @override
  String get cloudCustomWebdavTitle => '自訂 WebDAV';

  @override
  String get cloudCustomWebdavSubtitle => '點擊設定堅果雲/Nextcloud等';

  @override
  String get cloudCustomS3Title => 'S3 協議儲存';

  @override
  String get cloudCustomS3Subtitle => 'AWS S3 / Cloudflare R2 / MinIO';

  @override
  String get cloudBeeCountCloudTitle => 'BeeCount Cloud';

  @override
  String get cloudBeeCountCloudSubtitle => '自建雲服務 · 增量同步 · 多裝置協同';

  @override
  String get cloudConfigureBeeCountCloudTitle => '設定 BeeCount Cloud';

  @override
  String get cloudBeeCountCloudUrlLabel => '伺服器地址';

  @override
  String get cloudBeeCountCloudUrlHint => 'https://your-server.com';

  @override
  String get cloudBeeCountCloudApiPrefixLabel => 'API 前綴';

  @override
  String get cloudBeeCountCloudApiPrefixHint => '/api/v1';

  @override
  String get cloudBeeCountCloudEmailLabel => '電子郵件';

  @override
  String get cloudBeeCountCloudEmailHint => 'your@email.com';

  @override
  String get cloudBeeCountCloudPasswordLabel => '密碼';

  @override
  String get cloudBeeCountCloudPasswordHint => '輸入密碼';

  @override
  String get syncLedgerDeletedRemotely => '雲端帳本已刪除，已保留本機資料並暫停上傳此帳本。';

  @override
  String get cloudBeeCountCloudConnect => '登入並啟用';

  @override
  String get cloudBeeCountCloudVerifying => '正在驗證…';

  @override
  String get cloudBeeCountCloudInvalidUrl => '請輸入包含 http:// 或 https:// 的伺服器位址。';

  @override
  String get cloudBeeCountCloudLoginSuccess => '登入成功';

  @override
  String get cloudBeeCountCloudLoginFailed => '登入失敗';

  @override
  String get cloudBeeCountCloudSyncSubtitle => '增量同步 · 多裝置協同';

  @override
  String get cloudBeeCountCloudConnected => '已連接';

  @override
  String get cloudBeeCountCloudNotConnected => '未連接';

  @override
  String get cloudBeeCountCloudNotConnectedHint => '請先在雲服務設定中配置並登入';

  @override
  String get cloudBeeCountCloudAutoSync => '增量同步';

  @override
  String get cloudBeeCountCloudAutoSyncHint => '資料變更自動同步到雲端，無需手動操作';

  @override
  String get cloudBeeCountCloudMultiDevice => '多裝置協同';

  @override
  String get cloudBeeCountCloudMultiDeviceHint => '多台裝置間自動保持資料一致';

  @override
  String get cloudBeeCountCloudAttachment => '附件同步';

  @override
  String get cloudBeeCountCloudAttachmentHint => '帳單圖片等附件自動雲端備份';

  @override
  String get cloudTabOffline => '離線模式';

  @override
  String get cloudTabBackup => '備份同步';

  @override
  String get cloudTabCloudSync => '雲端協同';

  @override
  String get cloudIcloudSubtitle => '使用 Apple ID 自動同步';

  @override
  String get cloudIcloudNotAvailableTitle => 'iCloud 不可用';

  @override
  String get cloudIcloudNotAvailableMessage => '請在系統設定中登入 iCloud 帳戶後再試';

  @override
  String get cloudIcloudHelpTitle => 'iCloud 使用說明';

  @override
  String get cloudIcloudHelpPrerequisites => '前提條件';

  @override
  String get cloudIcloudHelpPrereq1 => '1. 裝置已登入 Apple ID';

  @override
  String get cloudIcloudHelpPrereq2 => '2. 已開啟 iCloud Drive';

  @override
  String get cloudIcloudHelpPrereq3 => '3. 裝置已連網';

  @override
  String get cloudIcloudHelpCheckTitle => '如何檢查 iCloud Drive';

  @override
  String get cloudIcloudHelpCheck1 => '1. 開啟「設定」';

  @override
  String get cloudIcloudHelpCheck2 => '2. 點擊頂部的 Apple ID';

  @override
  String get cloudIcloudHelpCheck3 => '3. 點擊「iCloud」';

  @override
  String get cloudIcloudHelpCheck4 => '4. 確保「iCloud 雲碟」已開啟';

  @override
  String get cloudIcloudHelpFaqTitle => '常見問題';

  @override
  String get cloudIcloudHelpFaq1 => '如果提示不可用，請檢查 iCloud Drive 是否開啟';

  @override
  String get cloudIcloudHelpFaq2 => '首次使用可能需要等待幾秒鐘初始化';

  @override
  String get cloudIcloudHelpFaq3 => '資料儲存在您的私人 iCloud 空間中';

  @override
  String get cloudIcloudHelpFaq4 => '同一 Apple ID 的裝置可自動同步';

  @override
  String get cloudIcloudHelpNote => 'iCloud 同步使用您的 Apple ID，無需額外設定';

  @override
  String get cloudSupabaseHelpTitle => 'Supabase 設定說明';

  @override
  String get cloudSupabaseHelpIntro => '什麼是 Supabase';

  @override
  String get cloudSupabaseHelpIntro1 => 'Supabase 是一個開源的後端即服務平台';

  @override
  String get cloudSupabaseHelpIntro2 => '提供免費方案，足夠個人使用';

  @override
  String get cloudSupabaseHelpIntro3 => '資料完全由您掌控';

  @override
  String get cloudSupabaseHelpSteps => '設定步驟';

  @override
  String get cloudSupabaseHelpStep1 => '1. 前往 supabase.com 註冊帳號';

  @override
  String get cloudSupabaseHelpStep2 => '2. 建立新專案（選擇免費方案）';

  @override
  String get cloudSupabaseHelpStep3 => '3. 進入專案設定 > API';

  @override
  String get cloudSupabaseHelpStep4 => '4. 複製 Project URL 和 anon key';

  @override
  String get cloudSupabaseHelpStep5 => '5. 貼到應用程式的設定中';

  @override
  String get cloudSupabaseHelpFaq => '常見問題';

  @override
  String get cloudSupabaseHelpFaq1 => '免費方案有 500MB 儲存空間';

  @override
  String get cloudSupabaseHelpFaq2 => '資料加密儲存，安全可靠';

  @override
  String get cloudSupabaseHelpFaq3 => '支援多裝置同步';

  @override
  String get cloudSupabaseHelpNote => '設定完成後需要註冊/登入帳號才能使用同步功能';

  @override
  String get cloudDetailedTutorial => '詳細教學';

  @override
  String get cloudWebdavHelpTitle => 'WebDAV 設定說明';

  @override
  String get cloudWebdavHelpIntro => '什麼是 WebDAV';

  @override
  String get cloudWebdavHelpIntro1 => 'WebDAV 是一種網路檔案通訊協定';

  @override
  String get cloudWebdavHelpIntro2 => '支援多種雲端硬碟和 NAS 裝置';

  @override
  String get cloudWebdavHelpIntro3 => '資料儲存在您自己的伺服器上';

  @override
  String get cloudWebdavHelpProviders => '支援的服務商';

  @override
  String get cloudWebdavHelpProvider1 => '• 堅果雲（推薦國內用戶）';

  @override
  String get cloudWebdavHelpProvider2 => '• Nextcloud / ownCloud';

  @override
  String get cloudWebdavHelpProvider3 => '• 群暉 / 威聯通 NAS';

  @override
  String get cloudWebdavHelpProvider4 => '• 其他支援 WebDAV 的服務';

  @override
  String get cloudWebdavHelpSteps => '設定步驟（以堅果雲為例）';

  @override
  String get cloudWebdavHelpStep1 => '1. 登入堅果雲網頁版';

  @override
  String get cloudWebdavHelpStep2 => '2. 點擊右上角帳戶名 > 帳戶資訊';

  @override
  String get cloudWebdavHelpStep3 => '3. 選擇「安全選項」標籤';

  @override
  String get cloudWebdavHelpStep4 => '4. 新增應用程式密碼（用於第三方應用程式）';

  @override
  String get cloudWebdavHelpStep5 => '5. 複製伺服器地址、帳號、應用程式密碼';

  @override
  String get cloudWebdavHelpNote => '建議使用應用程式專用密碼，而非帳號密碼';

  @override
  String get cloudS3HelpTitle => 'S3 儲存設定說明';

  @override
  String get cloudS3HelpIntro => '什麼是 S3';

  @override
  String get cloudS3HelpIntro1 => 'S3 是一種標準的物件儲存通訊協定';

  @override
  String get cloudS3HelpIntro2 => '支援多家雲端服務商';

  @override
  String get cloudS3HelpIntro3 => '資料儲存在您選擇的雲端服務中';

  @override
  String get cloudS3HelpProviders => '支援的服務商';

  @override
  String get cloudS3HelpProvider1 => '• AWS S3（Amazon Web Services）';

  @override
  String get cloudS3HelpProvider2 => '• Cloudflare R2（免費 10GB/月）';

  @override
  String get cloudS3HelpProvider3 => '• Backblaze B2（免費 10GB）';

  @override
  String get cloudS3HelpProvider4 => '• MinIO（自建服務）';

  @override
  String get cloudS3HelpProvider5 => '• 阿里雲 OSS';

  @override
  String get cloudS3HelpProvider6 => '• 騰訊雲 COS';

  @override
  String get cloudS3HelpProvider7 => '• 七牛雲 Kodo';

  @override
  String get cloudS3HelpSteps => '設定步驟（以 Cloudflare R2 為例）';

  @override
  String get cloudS3HelpStep1 => '1. 登入 Cloudflare 控制台';

  @override
  String get cloudS3HelpStep2 => '2. 進入 R2 > 建立儲存桶';

  @override
  String get cloudS3HelpStep3 => '3. 進入 R2 > 管理 R2 API 令牌';

  @override
  String get cloudS3HelpStep4 => '4. 建立 API 令牌並複製憑據';

  @override
  String get cloudS3HelpStep5 => '5. 貼上端點、存取金鑰、私密金鑰和儲存桶名稱';

  @override
  String get cloudS3HelpNote => '推薦使用 Cloudflare R2，提供 10GB 免費儲存且無流量費';

  @override
  String get cloudStatusNotTested => '未測試';

  @override
  String get cloudStatusNormal => '連線正常';

  @override
  String get cloudStatusFailed => '連線失敗';

  @override
  String get cloudCannotOpenLink => '無法開啟連結';

  @override
  String get cloudErrorAuthFailed => '認證失敗: API Key 無效';

  @override
  String cloudErrorServerStatus(String code) {
    return '伺服器返回狀態碼 $code';
  }

  @override
  String get cloudErrorWebdavNotSupported => '伺服器不支援 WebDAV 通訊協定';

  @override
  String get cloudErrorAuthFailedCredentials => '認證失敗: 使用者名稱或密碼錯誤';

  @override
  String get cloudErrorAccessDenied => '存取被拒絕: 請檢查權限';

  @override
  String cloudErrorPathNotFound(String path) {
    return '伺服器路徑不存在: $path';
  }

  @override
  String cloudErrorNetwork(String message) {
    return '網路錯誤: $message';
  }

  @override
  String get cloudTestSuccessTitle => '測試成功';

  @override
  String get cloudTestSuccessMessage => '連線正常，設定有效';

  @override
  String get cloudTestFailedTitle => '測試失敗';

  @override
  String get cloudTestFailedMessage => '連線失敗';

  @override
  String get cloudTestErrorTitle => '測試錯誤';

  @override
  String get cloudSwitchConfirmTitle => '切換雲端服務';

  @override
  String get cloudSwitchConfirmMessage => '切換雲端服務將登出目前帳號。確認切換？';

  @override
  String get cloudSwitchFailedTitle => '切換失敗';

  @override
  String get cloudSwitchFailedConfigMissing => '請先設定此雲端服務';

  @override
  String get cloudConfigInvalidTitle => '無效設定';

  @override
  String get cloudConfigInvalidMessage => '請填寫完整資訊';

  @override
  String get cloudSaveFailed => '儲存失敗';

  @override
  String cloudSwitchedTo(String type) {
    return '已切換至 $type';
  }

  @override
  String get cloudConfigureSupabaseTitle => '設定 Supabase';

  @override
  String get cloudConfigureWebdavTitle => '設定 WebDAV';

  @override
  String get cloudConfigureS3Title => '設定 S3';

  @override
  String get cloudSupabaseAnonKeyHintLong => '貼上完整的 anon key';

  @override
  String get cloudWebdavRemotePathHelp => '數據存储的远程目錄路径';

  @override
  String get cloudWebdavRemotePathLabel => '遠端路徑';

  @override
  String get cloudWebdavRemotePathHelperText => '資料儲存的遠端目錄路徑';

  @override
  String get accountsTitle => '資產管理';

  @override
  String get accountsEmptyMessage => '還沒有帳戶，點擊右上角添加';

  @override
  String get accountAddTooltip => '添加帳戶';

  @override
  String get accountAddButton => '添加帳戶';

  @override
  String get accountBalance => '餘額';

  @override
  String get accountUpdateBalance => '修改餘額';

  @override
  String get accountBalanceAdjustmentTitle => '確認餘額變更';

  @override
  String get accountBalanceAdjustmentChooseAction => '請選擇這次餘額變更的儲存方式';

  @override
  String get accountBalanceAdjustmentOnly => '僅修改餘額';

  @override
  String get accountBalanceAdjustmentOnlyMessage => '不會建立交易；歷史餘額趨勢會按新的餘額基準重新計算。';

  @override
  String get accountBalanceAdjustmentCreate => '產生平帳交易';

  @override
  String get accountBalanceAdjustmentCreateMessage => '同時新增一筆普通收入或支出，歸入「平帳」分類，並計入收支和預算統計。';

  @override
  String get accountBalanceAdjustmentConfirmOnly => '確認僅修改餘額';

  @override
  String get accountBalanceAdjustmentConfirmCreate => '確認並產生平帳交易';

  @override
  String get accountBalanceCurrent => '目前餘額';

  @override
  String get accountBalanceAfterAdjustment => '調整後餘額';

  @override
  String get accountBalanceDifference => '本次差額';

  @override
  String get accountBalanceUnchanged => '餘額沒有變化';

  @override
  String get accountEditTitle => '編輯帳戶';

  @override
  String get accountNewTitle => '新建帳戶';

  @override
  String get accountNameLabel => '帳戶名稱';

  @override
  String get accountNameHint => '例如：工商銀行、支付寶等';

  @override
  String get accountNameRequired => '請輸入帳戶名稱';

  @override
  String get accountNameDuplicate => '帳戶名稱已存在，請使用其他名稱';

  @override
  String get accountTypeLabel => '帳戶類型';

  @override
  String get accountTypeCash => '現金';

  @override
  String get accountTypeBankCard => '銀行卡';

  @override
  String get accountTypeCreditCard => '信用卡';

  @override
  String get accountTypeAlipay => '支付寶';

  @override
  String get accountTypeWechat => '微信';

  @override
  String get accountTypeOther => '其他';

  @override
  String get accountInitialBalance => '初始資金';

  @override
  String get accountInitialBalanceHint => '請輸入初始資金（可選）';

  @override
  String get accountDeleteWarningTitle => '確認刪除';

  @override
  String accountDeleteWarningMessage(int count) {
    return '該帳戶有 $count 筆關聯交易，刪除後交易記錄中的帳戶信息將被清空。確認刪除嗎？';
  }

  @override
  String get accountDeleteReview => '處理關聯交易';

  @override
  String get accountDeleteHint => '請為每筆交易選擇其他同幣別帳戶，或選擇一併刪除。';

  @override
  String accountDeletePending(int pending, int total) {
    return '待處理 $pending / $total';
  }

  @override
  String get accountDeleteBulkMove => '批次移動未處理項目';

  @override
  String get accountDeleteBulkHint => '僅移動符合條件的交易，無法移動的仍需單獨處理。';

  @override
  String get accountDeletePick => '選擇處理方式';

  @override
  String get accountDeleteWith => '一併刪除';

  @override
  String accountDeleteMove(String name) {
    return '移至 $name';
  }

  @override
  String get accountDeleteNoTarget => '沒有可用的同幣別帳戶，轉帳不能轉入原帳戶。';

  @override
  String accountDeleteSummary(String name, int moves, int deletions) {
    return '刪除「$name」並移動 $moves 筆、刪除 $deletions 筆交易？此操作無法復原。';
  }

  @override
  String accountDeleteRecurring(int count) {
    return '將停用 $count 個關聯的本機週期範本，保留範本供重新設定。';
  }

  @override
  String get accountDeleteStale => '帳戶或交易已有變動，請重新核對。';

  @override
  String get accountDeleteReadOnly => '關聯交易中有無法修改的共享帳本交易，不能刪除此帳戶。';

  @override
  String get accountDeletePayment => '請先撤銷關聯的退款、報銷或還款，或在清單中將它們也標記為刪除。';

  @override
  String get accountDeleteConfirm => '確認刪除該帳戶嗎？';

  @override
  String get accountSelectTitle => '選擇帳戶';

  @override
  String get accountNone => '不選擇帳戶';

  @override
  String get accountsEnableFeature => '啟用帳戶功能';

  @override
  String get accountHide => '隱藏帳戶';

  @override
  String get accountUnhide => '恢復帳戶';

  @override
  String get accountRestore => '恢復';

  @override
  String get accountHiddenTag => '已隱藏';

  @override
  String get accountHiddenSection => '已隱藏';

  @override
  String accountHiddenSectionSummary(int count, String total) {
    return '已隱藏 $count · 合計 $total';
  }

  @override
  String get accountHideConfirmTitle => '隱藏此帳戶？';

  @override
  String get accountHideConfirmBody => '隱藏後無法再記帳到它，新增記帳時也不再顯示；歷史交易與餘額保留，可隨時恢復。';

  @override
  String accountHideRecurringWarn(int count) {
    return '有 $count 個週期帳單在用此帳戶，隱藏後這些帳單將跳過產生，建議先改到其他帳戶。';
  }

  @override
  String get accountHideClearedDefault => '已取消其預設帳戶設定';

  @override
  String get accountHiddenToast => '已隱藏';

  @override
  String get accountRestoredToast => '已恢復';

  @override
  String get privacyOpenSourceUrlError => '無法打開鏈接';

  @override
  String get updateCorruptedFileTitle => '安裝包已損壞';

  @override
  String get updateCorruptedFileMessage => '檢測到之前下載的安裝包不完整或已損壞，是否刪除並重新下載？';

  @override
  String get welcomeTitle => '歡迎使用 BeeCount';

  @override
  String get welcomeDescription => '一個真正尊重您隱私的記帳應用';

  @override
  String get welcomeCurrencyDescription => '選擇您常用的貨幣，之後可以隨時在設定中更改';

  @override
  String get welcomeCreateDefaultLedger => '建立預設帳本';

  @override
  String get welcomePrivacyTitle => '開源透明 · 社群驅動';

  @override
  String get welcomePrivacyFeature1 => '100% 開源代碼，接受社區監督';

  @override
  String get welcomePrivacyFeature2 => '無隱私顧慮，資料完全本地儲存';

  @override
  String get welcomeOpenSourceFeature1 => '活躍的開發者社群，持續改進';

  @override
  String get welcomeViewGitHub => '訪問 GitHub 倉庫';

  @override
  String get welcomeCloudSyncTitle => '可選的雲端同步';

  @override
  String get welcomeCloudSyncDescription => 'BeeCount 支援多種同步方式，資料完全由你掌控';

  @override
  String get welcomeCloudSyncFeature1 => '完全離線使用，無需雲端服務';

  @override
  String get welcomeCloudSyncFeature2 => 'BeeCount Cloud 自建雲（多裝置即時協同 + Web 端）';

  @override
  String get welcomeCloudSyncFeature3 => 'iCloud / WebDAV / Supabase / S3 任選';

  @override
  String get widgetManagement => '桌面小組件';

  @override
  String get widgetManagementDesc => '在主屏幕快速查看收支情况';

  @override
  String get widgetPreview => '小組件預覽';

  @override
  String get widgetPreviewDesc => '小組件會自動顯示當前帳本的實際數據，主題色跟隨應用設置';

  @override
  String get widgetGalleryTitle => '組件庫';

  @override
  String get widgetGalleryDesc => '以下為示例效果，實際將顯示目前帳本的真實資料，主題色跟隨 App 設定';

  @override
  String get widgetGalleryGlanceTitle => '收支速覽';

  @override
  String get widgetGalleryGlanceDesc => '今日和本月收支一目了然';

  @override
  String get widgetGalleryNetWorthDesc => '總資產、總負債與淨值趨勢';

  @override
  String get widgetGalleryQuickAddTitle => '快速記帳';

  @override
  String get widgetGalleryQuickAddDesc => '查看常用分類，輕點卡片記一筆支出。';

  @override
  String get widgetGalleryBudgetDesc => '預算進度即時掌握';

  @override
  String get widgetGalleryRecentDesc => '快速查看最近幾筆帳單';

  @override
  String get widgetGalleryDashboardTitle => '綜合儀表盤';

  @override
  String get widgetDashboardTitle => '本月概覽';

  @override
  String get widgetGalleryDashboardDesc => '收支、趨勢與最近交易一屏看盡';

  @override
  String get widgetGalleryConsumptionRhythmDesc => '近 30 天消費節奏一眼看清';

  @override
  String get widgetGalleryBeeTrailDesc => '用蜂巢格養成每日記帳習慣';

  @override
  String get widgetSizeSmall => '小號';

  @override
  String get widgetSizeMedium => '中號';

  @override
  String get widgetSizeLarge => '大號';

  @override
  String get howToAddWidget => '如何添加小組件';

  @override
  String get iosWidgetStep1 => '長按主屏幕空白區域，進入編輯模式';

  @override
  String get iosWidgetStep2 => '點擊左上角的\"+\"按鈕';

  @override
  String get iosWidgetStep3 => '搜索並選擇\"蜜蜂記帳\"';

  @override
  String get iosWidgetStep4 => '選擇所需尺寸，將小工具加入主畫面';

  @override
  String get androidWidgetStep1 => '長按主屏幕空白區域';

  @override
  String get androidWidgetStep2 => '選擇\"小組件\"或\"Widgets\"';

  @override
  String get androidWidgetStep3 => '找到並長按\"蜜蜂記帳\"小組件';

  @override
  String get androidWidgetStep4 => '拖動到主屏幕合适位置';

  @override
  String get aboutWidget => '關于小組件';

  @override
  String get widgetDescription => '小工具顯示最近一次更新的帳本資料。語言和外觀設為跟隨系統時，可以在主畫面直接切換。';

  @override
  String get widgetQuickEntryTitle => '快捷記帳';

  @override
  String get widgetQuickEntryDesc => '輕點中型「收支速覽」左側記支出，右側記收入。「快速記帳」整張卡片都可以點按。轉帳可透過捷徑開啟 beecount://new?type=transfer。';

  @override
  String get appName => '蜜蜂記帳';

  @override
  String get monthSuffix => '月';

  @override
  String get todayExpense => '今日支出';

  @override
  String get todayIncome => '今日收入';

  @override
  String get monthExpense => '本月支出';

  @override
  String get monthIncome => '本月收入';

  @override
  String get autoScreenshotBilling => '截圖自動記帳';

  @override
  String get autoScreenshotBillingDesc => '截圖後自動識別支付資訊';

  @override
  String get autoScreenshotBillingTitle => '截圖自動記帳';

  @override
  String get featureDescription => '功能說明';

  @override
  String get featureDescriptionContent => '截圖支付頁面後，系統會自動識別金額和商家資訊，並建立支出記錄。\n\n⚡ 識別速度約 2-3 秒\n🤖 智慧配對分類\n📝 自動填寫備註';

  @override
  String get autoBilling => '自動記帳';

  @override
  String get enabled => '已啟用';

  @override
  String get disabled => '已停用';

  @override
  String get photosPermissionRequired => '需要相片權限才能監聽截圖';

  @override
  String get enableSuccess => '自動記帳已啟用';

  @override
  String get disableSuccess => '自動記帳已停用';

  @override
  String get autoBillingBatteryTitle => '保持背景執行';

  @override
  String get autoBillingBatteryGuideTitle => '電池最佳化設定';

  @override
  String get autoBillingBatteryDesc => '自動記帳需要應用程式在背景保持執行。部分手機會在鎖屏後自動清理背景應用程式，導致自動記帳功能失效。建議關閉電池最佳化以確保功能正常工作。';

  @override
  String get autoBillingCheckBattery => '檢查電池最佳化狀態';

  @override
  String get autoBillingBatteryWarning => '⚠️ 未關閉電池最佳化，應用程式可能會被系統自動清理，導致自動記帳失效。建議點擊上方「前往設定」按鈕關閉電池最佳化。';

  @override
  String get enableFailed => '啟用失敗';

  @override
  String get disableFailed => '停用失敗';

  @override
  String get iosAutoFeatureDesc => '透過 iOS「捷徑」應用程式，實現截圖後自動識別支付資訊並記帳。設定後，每次截圖都會自動觸發識別。';

  @override
  String get iosAutoShortcutConfigTitle => '設定步驟（推薦方式 - URL 參數傳遞）：';

  @override
  String get iosAutoShortcutStep1 => '開啟「捷徑」應用程式，點擊右上角「+」建立新捷徑';

  @override
  String get iosAutoShortcutStep2 => '新增「截圖」操作';

  @override
  String get iosAutoShortcutStep3 => '搜尋並新增「蜜蜂記帳 - 截圖自動記帳」操作';

  @override
  String get iosAutoShortcutStep4 => '將「蜜蜂記帳」的截圖參數設定為上一步的「截圖」';

  @override
  String get iosAutoShortcutStep5 => '（可選）在系統設定 > 輔助使用 > 觸控 > 輕點背面中，綁定此捷徑';

  @override
  String get iosAutoShortcutStep6 => '完成！支付時雙擊手機背部即可快速記帳';

  @override
  String get iosAutoShortcutRecommendedTip => '✅ 推薦：在「輕點背面」中綁定捷徑後，支付時雙擊手機背部即可自動截圖並識別記帳，無需手動截圖。';

  @override
  String get iosAutoBackTapTitle => '💡 雙擊背面快速觸發（推薦）';

  @override
  String get iosAutoBackTapDesc => '設定 > 輔助使用 > 觸控 > 背面輕點\n• 選擇「點兩下」或「點三下」\n• 選擇剛建立的捷徑\n• 完成後，支付時雙擊手機背面即可自動記帳，無需截圖';

  @override
  String get iosAutoTutorialTitle => '影片教學';

  @override
  String get iosAutoTutorialDesc => '查看詳細設定影片教學';

  @override
  String get iosAutoImportTitle => '一鍵取得捷徑';

  @override
  String get iosAutoImportDesc => '點擊下方按鈕，自動匯入已設定好的「截圖 → 自動記帳」捷徑，無需手動新增“截圖”操作和連接參數。匯入後建議在「輕點背面」中綁定它。';

  @override
  String get iosAutoImportButton => '取得捷徑';

  @override
  String get iosAutoImportFailed => '無法開啟捷徑連結，請檢查網路後重試';

  @override
  String get iosAutoManualConfigTitle => '手動設定（進階）';

  @override
  String get iosAutoManualConfigDesc => '若一鍵匯入無法使用，可依照以下步驟手動建立捷徑。';

  @override
  String get aiSettingsTitle => 'AI 服務設定';

  @override
  String get aiSettingsSubtitle => '設定 AI 服務商和能力綁定';

  @override
  String get aiEnableTitle => '啟用 AI 小助手';

  @override
  String get aiEnableSubtitle => '使用 AI 視覺識別帳單截圖,提取金額、商家、時間等資訊,並支援自然語言對話';

  @override
  String get aiEnableToastOn => 'AI 小助手已啟用';

  @override
  String get aiEnableToastOff => 'AI 小助手已關閉';

  @override
  String get aiStrategyTitle => '執行策略';

  @override
  String get aiStrategyLocalFirst => '本機優先（推薦）';

  @override
  String get aiStrategyCloudFirst => '雲端優先';

  @override
  String get aiStrategyCloudFirstDesc => '優先使用雲端 API，失敗後降級到本機';

  @override
  String get aiStrategyLocalOnly => '僅本機';

  @override
  String get aiStrategyCloudOnly => '僅雲端';

  @override
  String get aiStrategyCloudOnlyDesc => '只使用雲端 API，不下載模型';

  @override
  String get aiStrategyUnavailable => '本機模型訓練中，敬請期待';

  @override
  String aiStrategySwitched(String strategy) {
    return '已切換: $strategy';
  }

  @override
  String get aiCloudApiKeyHint => '輸入智譜 AI 的 API Key';

  @override
  String get aiCloudApiKeyHintCustom => '輸入 API Key';

  @override
  String get aiCloudApiKeyHelper => 'GLM-*-Flash 模型完全免費';

  @override
  String get aiCloudApiGetKey => '取得 API Key';

  @override
  String get aiCloudApiTutorial => '詳細教學';

  @override
  String get aiCloudApiTestKey => '測試連線';

  @override
  String get aiChatConfigWarning => '未設定 AI 服務商，請先在設定中新增並綁定';

  @override
  String get aiChatGoToSettings => '前往設定';

  @override
  String get aiOcrRecognizing => '正在識別帳單...';

  @override
  String get aiOcrNoAmount => '未識別到有效金額，請手動記帳';

  @override
  String get aiNotConfiguredHint => '未配置 AI 服務，請前往「我的 → 智慧記帳 → AI 服務設定」配置';

  @override
  String get aiOcrCheckLog => '識別失敗，請查看日誌瞭解詳情';

  @override
  String get aiOcrNoBill => '未識別到帳單資訊，請確認圖片是帳單後重試';

  @override
  String get aiNotConfiguredNotificationTitle => '❌ 無法識別截圖';

  @override
  String get aiNotConfiguredNotificationBody => '未配置 AI 服務，點選前往設定';

  @override
  String get autoBillingNotifyDetectedTitle => '✅ 偵測到截圖';

  @override
  String get autoBillingNotifyWaitingFileBody => '正在等待檔案寫入...';

  @override
  String get autoBillingNotifyRecognizingScreenshotTitle => '正在識別截圖...';

  @override
  String get autoBillingNotifyVisionAnalyzingBody => '正在呼叫 AI 視覺分析支付資訊，請稍候';

  @override
  String get autoBillingNotifyRecognizingTextTitle => '⏳ 正在識別';

  @override
  String get autoBillingNotifyTextAnalyzingBody => '正在呼叫 AI 解析支付資訊...';

  @override
  String get autoBillingNotifyRecognizeFailedTitle => '❌ 識別失敗';

  @override
  String get autoBillingNotifyRecognizeFailedBody => '無法從截圖提取帳單資訊，請檢查 AI 配置或圖片';

  @override
  String get autoBillingNotifyNoBillTitle => '未識別到帳單';

  @override
  String get autoBillingNotifyNoBillBody => '這張截圖未識別到帳單資訊，可能不是帳單';

  @override
  String get autoBillingNotifyFileUnavailableTitle => '識別失敗';

  @override
  String get autoBillingNotifyFileUnavailableBody => '截圖檔案不可用';

  @override
  String get autoBillingNotifyNoLedgerTitle => '❌ 自動記帳失敗';

  @override
  String get autoBillingNotifyNoLedgerBody => '無可用帳本，請先建立帳本';

  @override
  String get autoBillingNotifyNoAmountBody => '未能識別出金額資訊';

  @override
  String get autoBillingNotifyCreateFailedTitle => '❌ 建立失敗';

  @override
  String get autoBillingNotifyCreateFailedBody => '無法建立交易記錄';

  @override
  String get autoBillingNotifyProcessFailedTitle => '❌ 處理失敗';

  @override
  String autoBillingNotifyProcessFailedBody(String error) {
    return '錯誤：$error';
  }

  @override
  String autoBillingNotifySuccessSingleTitle(String amount) {
    return '✅ 自動記帳成功 ¥$amount';
  }

  @override
  String autoBillingNotifySuccessMultiTitle(int count) {
    return '✅ 自動記帳成功 $count 筆';
  }

  @override
  String autoBillingNotifySuccessMultiBody(String amount) {
    return '合計 ¥$amount';
  }

  @override
  String autoBillingNotifySuccessSingleBodyNote(String note) {
    return '備註：$note';
  }

  @override
  String get autoBookingUndone => '已撤銷這筆自動記帳';

  @override
  String get autoBookingUnlock => '請解鎖後再撤銷這筆帳單';

  @override
  String get autoBillingNotifySuccessSingleBodyDefault => '已自動建立記錄';

  @override
  String get aiOcrNoLedger => '未找到帳本';

  @override
  String aiBillingRateMissingHint(String currency) {
    return '⚠️ 未取得 $currency 匯率，已按 1:1 暫記，可在統計頁「補折算」修正';
  }

  @override
  String get aiPromptVarCurrencies => '帳本主幣種 + 已在用的外幣帳戶';

  @override
  String get aiPromptVarBillGuard => '帳單過濾段（僅截圖 / 自動記帳時注入）';

  @override
  String aiPromptMissingVarsHint(String vars) {
    return '你的自訂範本缺少這些變數，對應能力會失效：$vars';
  }

  @override
  String aiPromptInsertVarSection(String name) {
    return '插入 $name 段落';
  }

  @override
  String aiPromptVarSectionInserted(String name) {
    return '已追加 $name 段落，確認後儲存';
  }

  @override
  String aiOcrSuccess(String type, String amount) {
    return '✅ $type帳單建立成功 ¥$amount';
  }

  @override
  String aiOcrFailed(String error) {
    return '識別失敗: $error';
  }

  @override
  String get aiOcrCreateFailed => '建立帳單失敗';

  @override
  String get aiTypeIncome => '收入';

  @override
  String get aiTypeExpense => '支出';

  @override
  String get cloudSyncPageTitle => '雲同步';

  @override
  String get cloudSyncPageSubtitle => '手動上傳和下載帳本資料';

  @override
  String get cloudTutorialTitle => '使用教程';

  @override
  String get cloudTutorialIntro => 'BeeCount Cloud 是可自建的雲同步服務端,支援多裝置即時協同。流程很簡單:';

  @override
  String get cloudTutorialStep1Title => '第一步:部署或選擇伺服器';

  @override
  String get cloudTutorialStep1Desc => '自行部署:Docker 一行指令拉起(詳見 GitHub README 的 Docker 指南)。或直接使用朋友/團隊既有的 BeeCount Cloud 伺服器。';

  @override
  String get cloudTutorialStep2Title => '第二步:取得帳號';

  @override
  String get cloudTutorialStep2Desc => 'BeeCount Cloud 不支援自助註冊(避免公網服務被濫用)。自行部署:Docker 首次啟動日誌會印出隨機管理員帳密,直接用。加入他人伺服器:請管理員在 Web 後台 →「使用者」裡為你建立帳號。';

  @override
  String get cloudTutorialStep3Title => '第三步:登入並開啟同步';

  @override
  String get cloudTutorialStep3Desc => '在雲端服務中選擇 BeeCount Cloud，填寫伺服器位址、電子信箱和密碼，點選「登入並啟用」。如果開啟了雙重驗證，請依提示完成驗證。登入後會自動同步帳本。';

  @override
  String get cloudTutorialStep4Title => '第四步:其他裝置登入';

  @override
  String get cloudTutorialStep4Desc => '手機、平板、Web 三端用同一帳號登入,資料即刻互通。修改數秒內互相感知。';

  @override
  String get cloudTutorialTipTitle => '小提示';

  @override
  String get cloudTutorialTipDesc => 'Web 端地址 = 伺服器位址,瀏覽器直接開啟即可。登入後可管理帳本、成員、查看紀錄。';

  @override
  String get cloudTutorialFeaturesTitle => '特色功能';

  @override
  String get cloudTutorialFeature1 => '📱 多裝置即時協同:手機 A + 手機 B + Web 三端同帳號,資料秒級同步';

  @override
  String get cloudTutorialFeature2 => '🌐 內建 Web 管理端:一個 Docker 映像檔含 server + web,瀏覽器即可使用';

  @override
  String get cloudTutorialFeature3 => '👥 多用戶獨立:一個伺服器可多人註冊,各自資料完全隔離';

  @override
  String get cloudTutorialFeature4 => '🤝 共享帳本:邀請家人 / 團隊一起記同一本,即時秒級同步';

  @override
  String get cloudTutorialGotIt => '我知道了';

  @override
  String get cloudSyncHint => '下載時可自動對比差異並逐條預覽。非即時同步，請避免多裝置同時編輯同一帳本。同步範圍為帳本資料（含關聯的帳戶、分類、標籤），不含附件。';

  @override
  String get cloudSyncNow => '立即同步';

  @override
  String get cloudSyncNowHint => '推送本機變更並拉取遠端更新';

  @override
  String get cloudSyncInProgress => '正在同步...';

  @override
  String cloudSyncComplete(int pushed, int pulled) {
    return '同步完成：推送 $pushed 條，拉取 $pulled 條';
  }

  @override
  String get cloudAutoSyncHint => '資料變更後自動同步到雲端';

  @override
  String get dataManagement => '資料管理';

  @override
  String get dataManagementDesc => '匯入匯出、分類、標籤與附件';

  @override
  String get dataManagementPageTitle => '資料管理';

  @override
  String get dataManagementPageSubtitle => '管理帳單資料和分類';

  @override
  String get dataManagementAttachmentHint => '還原資料時，請先匯入附件包，再匯入帳本資料（CSV或雲同步），以確保附件正確關聯。';

  @override
  String get smartBilling => '智慧記帳';

  @override
  String get smartBillingDesc => 'AI 辨識、自動記帳、週期與提醒';

  @override
  String get smartBillingPageTitle => '智慧記帳';

  @override
  String get smartBillingPageSubtitle => 'AI和自動化記帳功能';

  @override
  String get smartBillingGuideHint => '長按首頁底部的「＋」即可選擇記帳方式。';

  @override
  String get smartBillingImageBilling => '圖片記帳';

  @override
  String get smartBillingImageBillingDesc => '長按「記帳」，從相簿選擇付款截圖';

  @override
  String get smartBillingImageBillingGuide => '選擇「相簿」，選取付款截圖。AI 會辨識金額、商家和交易時間。';

  @override
  String get smartBillingVisionAIRequired => '請在「我的 → 智慧記帳 → AI 服務設定」設定圖片理解服務。';

  @override
  String get smartBillingCameraBilling => '拍照記帳';

  @override
  String get smartBillingCameraBillingDesc => '長按「記帳」選擇拍照，拍攝單據';

  @override
  String get smartBillingCameraBillingGuide => '選擇「拍照」，對準單據拍攝。請確保金額、商家和交易時間清晰可見，方便 AI 辨識。';

  @override
  String get smartBillingVoiceBilling => '語音記帳';

  @override
  String get smartBillingVoiceBillingDesc => '長按「記帳」選擇語音，說出金額和用途';

  @override
  String get smartBillingVoiceBillingGuide => '選擇「語音」，說出金額和用途，例如「午餐花了 28 元」。AI 會將語音轉成文字並擷取帳單資訊。';

  @override
  String get smartBillingAIRequired => '請在「我的 → 智慧記帳 → AI 服務設定」設定語音轉文字服務。';

  @override
  String get smartBillingAutoTags => '自動關聯標籤';

  @override
  String get smartBillingAutoTagsDesc => '智慧記帳時自動根據分類關聯常用標籤';

  @override
  String get smartBillingAutoAttachment => '圖片記帳加入附件';

  @override
  String get smartBillingAutoAttachmentDesc => '圖片/拍照記帳時自動將原圖新增為附件';

  @override
  String get autoScreenshotBillingIosTitle => '捷徑記帳';

  @override
  String get autoScreenshotBillingIosDesc => '透過快捷指令自動識別支付資訊記帳';

  @override
  String get shareBilling => '分享記帳';

  @override
  String get shareBillingDesc => '從支付寶/微信分享支付截圖即可記帳';

  @override
  String get shareBillingGuide => '在支付寶、微信、相簿等應用中看到支付截圖時，點擊「分享」並選擇「蜜蜂記帳」，即可自動識別金額、商家、時間等資訊並記帳，無需先儲存截圖。';

  @override
  String get shareBillingActionHint => '分享後會在背景自動識別記帳，無需手動開啟蜜蜂記帳';

  @override
  String get automation => '週期與提醒';

  @override
  String get automationDesc => '週期記帳、記帳提醒';

  @override
  String get automationPageTitle => '週期與提醒';

  @override
  String get automationPageSubtitle => '週期記帳和提醒設定';

  @override
  String get appearanceSettings => '外觀與主題';

  @override
  String get appearanceSettingsDesc => '主題色、顯示縮放與深色模式';

  @override
  String get appearanceSettingsPageTitle => '外觀與主題';

  @override
  String get appearanceSettingsPageSubtitle => '主題、配色和顯示縮放';

  @override
  String get about => '關於';

  @override
  String get aboutDesc => '版本資訊與日誌';

  @override
  String get mineRateApp => '給應用評分';

  @override
  String get mineRateAppSubtitle => '在App Store上為我們打分';

  @override
  String get aboutPageTitle => '關於';

  @override
  String get aboutPageSubtitle => '自用修改版';

  @override
  String get aboutPageLoadingVersion => '載入版本號中...';

  @override
  String get aboutWebsite => '官方網站';

  @override
  String get aboutGitHubRepo => 'GitHub 儲存庫';

  @override
  String get aboutXiaohongshu => '小紅書';

  @override
  String get aboutDouyin => '抖音';

  @override
  String get aboutTelegram => 'Telegram 群';

  @override
  String get aboutSupportDevelopment => '支持開發';

  @override
  String get aboutSupportDevelopmentSubtitle => '請開發者喝杯咖啡';

  @override
  String get aboutDeveloperStoryTitle => '開發者的話';

  @override
  String get aboutDeveloperStory => '從 2015 年實習起，我堅持記帳至今已超過十年。因為擔心記帳軟體的廣告、付費、隱私洩露和停運跑路，我決定自己做一個——最初只是給自己和家人用的小工具。\n\n2025 年 9 月，蜜蜂記帳發佈了第一個版本。說實話，那時候心裡沒什麼底，不知道會不會有人用。但慢慢地，開始收到用戶的回饋——有人說終於找到了一款乾淨的記帳軟體，有人提了很好的建議，也有人默默給了五星好評。每一條回饋都讓我覺得，這件事值得繼續做下去。\n\n蜜蜂記帳沒有廣告、沒有會員、完全免費開源。你的每一筆資料都只存在你自己的手機裡，不會被上傳到任何第三方伺服器。但上架和維護一款 App 並非零成本——開發者帳號、伺服器等開支目前靠社群捐贈勉強支撐，每一次適配新系統、修復 Bug、開發新功能，也都是工作之餘一點點完成的。\n\n如果你覺得蜜蜂記帳對你有幫助，一個好評、一次分享或一筆捐贈，都能讓這個小專案走得更遠。謝謝你的信任。';

  @override
  String get aboutRelatedProducts => '更多產品';

  @override
  String get aboutBeeAssets => '蜜蜂家當 BeeAssets';

  @override
  String get aboutBeeAssetsSubtitle => '視覺化你的全部資產配置';

  @override
  String get aboutBeeAssetsIntro => '蜜蜂記帳側重日常流水,蜜蜂家當是它的開源姐妹產品,專注資產配置視覺化:跨帳戶淨資產趨勢、房產 / 投資 / 加密資產分類、收益率與持倉時長、配置占比一目了然。完全開源免費,資料本機加密,不上傳任何個人資訊。';

  @override
  String get aboutBeeDNS => '蜜蜂域名 BeeDNS';

  @override
  String get aboutBeeDNSSubtitle => '簡潔高效的 DNS 管理工具';

  @override
  String get aboutBeeDNSIntro => '如果你的域名分散在 Cloudflare 和阿里雲,蜜蜂域名把它們聚合在一處管理:批次改記錄、A/AAAA 切換、解析遷移、子網域批次管理 — 不用在兩家控制台來回切。';

  @override
  String get aboutSunkept => '曦紀 Sunkept';

  @override
  String get aboutSunkeptSubtitle => '倒數日與紀念日';

  @override
  String get aboutSunkeptIntro => '用主畫面小工具查看倒數和紀念日。iPhone 支援動態島和鎖定畫面的即時動態。';

  @override
  String get aboutSunkeptAndroidBetaGuide => '1. 點「寄送郵件」，附上 Google Play 登入信箱。\n2. 獲准後用同一帳號在測試頁點「成為測試人員」。\n3. 前往 Google Play 安裝曦紀。';

  @override
  String get aboutSunkeptJoinAndroidBeta => '開啟 Google Play 測試頁面';

  @override
  String get productPromoAndroidTitle => '申請加入內測';

  @override
  String get productPromoAndroidMessage => '這款 App 還在 Google Play 內測階段,需要邀請才能下載。\n\n申請方式:寄信給我們,告訴我們你的 Google 帳號信箱(必填),以及簡單說明使用場景(選填)。我們會在 1-3 天內回覆並加你到內測白名單。';

  @override
  String get productPromoOpenStore => '前往應用商店';

  @override
  String get productPromoTestFlight => 'TestFlight 內測';

  @override
  String get productPromoLearnMore => 'Pro';

  @override
  String get productPromoEmailLabel => '申請信箱(點擊複製)';

  @override
  String get productPromoCopiedToast => '信箱已複製到剪貼簿';

  @override
  String get productPromoMailUnavailable => '未偵測到郵件應用,信箱已複製到剪貼簿,請開啟任意郵件應用貼上寄出';

  @override
  String get productPromoEmailButton => '寄送郵件';

  @override
  String get productPromoWebsiteButton => '前往官網';

  @override
  String productPromoEmailSubject(String productName) {
    return '申請內測 - $productName';
  }

  @override
  String productPromoEmailBody(String productName) {
    return '你好,\n\n我希望加入「$productName」的 Google Play 內測,我的 Google 帳號信箱是:\n\n(請填寫你的 Gmail / Google 帳號信箱)\n\n謝謝!';
  }

  @override
  String get logCenterTitle => '日誌中心';

  @override
  String get logCenterSubtitle => '查看應用程式執行日誌';

  @override
  String get logCenterSearchHint => '搜尋日誌內容或標籤...';

  @override
  String get logCenterFilterLevel => '日誌級別';

  @override
  String get logCenterFilterPlatform => '平台';

  @override
  String get logCenterTotal => '全部';

  @override
  String get logCenterFiltered => '已過濾';

  @override
  String get logCenterEmpty => '暫無日誌';

  @override
  String get logCenterExport => '匯出';

  @override
  String get logCenterClear => '清空';

  @override
  String get logCenterExportFailed => '匯出失敗';

  @override
  String get logCenterClearConfirmTitle => '清空日誌';

  @override
  String get logCenterClearConfirmMessage => '確定要清空所有日誌嗎？此操作無法復原。';

  @override
  String get logCenterCleared => '日誌已清空';

  @override
  String get logCenterCopied => '已複製到剪貼簿';

  @override
  String get logCenterErrors => '錯誤';

  @override
  String get logCenterNoErrors => '目前沒有錯誤日誌';

  @override
  String logCenterOtherLogs(int count) {
    return '還有 $count 筆其他層級的日誌';
  }

  @override
  String get logCenterNoMatches => '沒有符合篩選條件的日誌';

  @override
  String get logCenterViewAll => '查看全部日誌';

  @override
  String logCenterSearchAll(int count) {
    return '在全部日誌中搜尋（$count）';
  }

  @override
  String get logCenterResetFilters => '清除篩選，查看全部';

  @override
  String get logShareTitle => '分享日誌';

  @override
  String logShareScope(int count) {
    return '將分享全部 $count 筆日誌原文。';
  }

  @override
  String get logShareOriginalHint => '原文可能包含電子郵件、帳務內容或服務位址。';

  @override
  String get logSharePreview => '檔案預覽';

  @override
  String get logShareFullscreen => '全螢幕';

  @override
  String get logShareSend => '分享 TXT 檔案';

  @override
  String get logSharePreparing => '正在準備檔案…';

  @override
  String get logShareLoadFailed => '無法產生日誌檔案。';

  @override
  String get logShareFailed => '無法開啟系統分享。可以重試或儲存這份檔案。';

  @override
  String get logShareSaveFile => '儲存檔案';

  @override
  String get logShareSaveFailed => '儲存失敗，可以重試。';

  @override
  String get logShareSubject => 'BeeCount 執行日誌';

  @override
  String get configImportExportTitle => '配置匯入匯出';

  @override
  String get configImportExportSubtitle => '備份和恢復應用配置';

  @override
  String get configImportExportInfoTitle => '功能說明';

  @override
  String get configImportExportInfoMessage => '此功能用於匯出和匯入應用配置，包括雲端服務配置、AI配置等。配置檔案採用YAML格式，方便檢視和編輯。\\n\\n⚠️ 配置檔案包含敏感資訊（如API金鑰、密碼等），請妥善保管。';

  @override
  String get configExportTitle => '匯出配置';

  @override
  String get configExportSubtitle => '將目前配置匯出為YAML檔案';

  @override
  String get configExportShareSubject => 'BeeCount 配置檔案';

  @override
  String get configExportSuccess => '配置匯出成功';

  @override
  String get configExportFailed => '配置匯出失敗';

  @override
  String get configImportTitle => '匯入配置';

  @override
  String get configImportSubtitle => '從YAML檔案恢復配置';

  @override
  String get configImportNoFilePath => '未選擇檔案';

  @override
  String get configImportConfirmTitle => '確認匯入';

  @override
  String get configImportSuccess => '配置匯入成功';

  @override
  String get configImportFailed => '配置匯入失敗';

  @override
  String get configImportRestartTitle => '需要重新啟動';

  @override
  String get configImportRestartMessage => '配置已匯入，部分配置需要重新啟動應用程式後生效。';

  @override
  String get configImportExportIncludesTitle => '包含的配置項';

  @override
  String configExportSavedTo(String path) {
    return '已儲存至: $path';
  }

  @override
  String get configExportViewContent => '檢視內容';

  @override
  String get configExportCopyContent => '複製內容';

  @override
  String get configExportContentCopied => '已複製到剪貼簿';

  @override
  String get configExportReadFileFailed => '讀取檔案失敗';

  @override
  String get configIncludeLedgers => '帳本';

  @override
  String get configIncludeSupabase => 'Supabase 雲端服務配置';

  @override
  String get configIncludeWebdav => 'WebDAV 雲端服務配置';

  @override
  String get configIncludeS3 => 'S3 雲端服務配置';

  @override
  String get configIncludeAI => 'AI 智慧識別配置';

  @override
  String get configIncludeAISubtitle => '服務商、能力綁定、模型設定等';

  @override
  String get configIncludeAppSettings => '應用程式設定（語言、外觀、提醒、預設帳戶等）';

  @override
  String get configIncludeRecurringTransactions => '週期帳單';

  @override
  String get configIncludeAccounts => '帳戶';

  @override
  String get configIncludeCategories => '分類';

  @override
  String get configIncludeTags => '標籤';

  @override
  String get configIncludeBudgets => '預算';

  @override
  String get configIncludeOtherSettings => '其他設定';

  @override
  String get configIncludeOtherSettingsSubtitle => '包含雲端服務配置、AI配置、應用程式設定等';

  @override
  String get configExportSelectTitle => '選擇匯出內容';

  @override
  String get configExportPreviewTitle => '匯出預覽';

  @override
  String get configExportConfirmTitle => '確認匯出';

  @override
  String get configImportSelectTitle => '選擇匯入內容';

  @override
  String get configImportPreviewTitle => '匯入預覽';

  @override
  String get ledgersConflictTitle => '同步衝突';

  @override
  String get ledgersConflictMessage => '本地和雲端帳本資料不一致，請選擇操作：';

  @override
  String ledgersConflictLocalInfo(int count) {
    return '本地：$count 筆帳單';
  }

  @override
  String ledgersConflictRemoteInfo(int count) {
    return '雲端：$count 筆帳單';
  }

  @override
  String ledgersConflictRemoteUpdated(String time) {
    return '雲端更新：$time';
  }

  @override
  String ledgersConflictLocalFingerprint(String fp) {
    return '本地指紋：$fp';
  }

  @override
  String ledgersConflictRemoteFingerprint(String fp) {
    return '雲端指紋：$fp';
  }

  @override
  String get ledgersConflictUpload => '上傳到雲端';

  @override
  String get ledgersConflictDownload => '下載到本地';

  @override
  String get ledgersConflictUploading => '正在上傳...';

  @override
  String get ledgersConflictDownloading => '正在下載...';

  @override
  String get ledgersConflictUploadSuccess => '上傳成功';

  @override
  String ledgersConflictDownloadSuccess(int inserted) {
    return '下載完成，新增 $inserted 筆帳單';
  }

  @override
  String get storageManagementTitle => '儲存空間管理';

  @override
  String get storageManagementSubtitle => '清理快取釋放空間';

  @override
  String get storageAIModels => 'AI模型';

  @override
  String get storageAPKFiles => '安裝包';

  @override
  String get storageNoData => '無資料';

  @override
  String get storageFiles => '個檔案';

  @override
  String get storageHint => '點擊項目可清理對應的快取檔案';

  @override
  String get storageClearConfirmTitle => '確認清理';

  @override
  String storageClearAIModelsMessage(String size) {
    return '確定要清理所有AI模型嗎？大小：$size';
  }

  @override
  String storageClearAPKMessage(String size) {
    return '確定要清理所有安裝包嗎？大小：$size';
  }

  @override
  String get storageClearSuccess => '清理成功';

  @override
  String get accountNoTransactions => '無交易記錄';

  @override
  String get accountTransactionHistory => '交易歷史';

  @override
  String get accountTotalBalance => '淨資產';

  @override
  String get accountCurrencyLocked => '該帳戶已有交易記錄，無法變更幣別';

  @override
  String get accountDefaultIncomeTitle => '預設收入帳戶';

  @override
  String get accountDefaultExpenseTitle => '預設支出帳戶';

  @override
  String get accountDefaultNone => '不設定';

  @override
  String get commonNotice => '提示';

  @override
  String get transferTitle => '轉帳';

  @override
  String get transferIconSettings => '轉帳圖示設定';

  @override
  String get transferIconSettingsDesc => '自訂轉帳記錄的顯示圖示';

  @override
  String get transferSwapAccounts => '互換轉出和轉入帳戶';

  @override
  String get transferFromAccount => '轉出帳戶';

  @override
  String get transferToAccount => '轉入帳戶';

  @override
  String get transferSelectAccount => '選擇帳戶';

  @override
  String get transferCreateSuccess => '轉帳記錄建立成功';

  @override
  String get transferUpdateSuccess => '轉帳記錄更新成功';

  @override
  String get transferDifferentCurrencyError => '轉帳只支援相同幣別的帳戶';

  @override
  String get transferToPrefix => '轉入';

  @override
  String get transferFromPrefix => '轉出';

  @override
  String get welcomeCategoryModeTitle => '選擇分類模式';

  @override
  String get welcomeCategoryModeDescription => '選擇適合您需求的分類結構';

  @override
  String get welcomeCategoryModeFlatTitle => '扁平分類';

  @override
  String get welcomeCategoryModeFlatDescription => '簡單快捷';

  @override
  String get welcomeCategoryModeFlatFeature1 => '扁平化結構，簡單易用';

  @override
  String get welcomeCategoryModeFlatFeature2 => '適合簡單分類需求';

  @override
  String get welcomeCategoryModeFlatFeature3 => '快速選擇，高效記帳';

  @override
  String get welcomeCategoryModeHierarchicalTitle => '階層分類';

  @override
  String get welcomeCategoryModeHierarchicalDescription => '精細管理';

  @override
  String get welcomeCategoryModeHierarchicalFeature1 => '支援父子分類層級';

  @override
  String get welcomeCategoryModeHierarchicalFeature2 => '更精細的交易分類';

  @override
  String get welcomeCategoryModeHierarchicalFeature3 => '適合精細化管理';

  @override
  String get welcomeCategoryModeNoneTitle => '不建立分類';

  @override
  String get welcomeCategoryModeNoneDescription => '完全自訂，按需新增';

  @override
  String get welcomeCategoryModeNoneFeature1 => '不預設任何分類';

  @override
  String get welcomeCategoryModeNoneFeature2 => '完全按自己需求建立';

  @override
  String get welcomeCategoryModeNoneFeature3 => '適合有特殊分類需求的使用者';

  @override
  String get welcomeExistingUserTitle => '老用戶？';

  @override
  String get welcomeExistingUserButton => '匯入配置';

  @override
  String get welcomeImportingConfig => '正在匯入配置...';

  @override
  String get welcomeImportSuccess => '配置匯入成功';

  @override
  String welcomeImportFailed(String error) {
    return '配置匯入失敗: $error';
  }

  @override
  String get welcomeImportNoFile => '未選擇檔案';

  @override
  String get welcomeImportAttachmentTitle => '匯入附件';

  @override
  String get welcomeImportAttachmentDesc => '檢測到您匯入了配置檔案，是否需要匯入附件檔案？';

  @override
  String get welcomeImportAttachmentButton => '選擇附件檔案';

  @override
  String get welcomeImportAttachmentSkip => '跳過';

  @override
  String welcomeImportAttachmentSuccess(int imported) {
    return '附件匯入完成：匯入 $imported 個';
  }

  @override
  String welcomeImportAttachmentFailed(String error) {
    return '附件匯入失敗: $error';
  }

  @override
  String get welcomeImportingAttachment => '正在匯入附件...';

  @override
  String get iosVersionWarningTitle => '需要 iOS 16.0 或更高版本';

  @override
  String get iosVersionWarningDesc => '截圖自動記帳功能使用了 iOS 16 引入的 App Intents 框架。您的裝置系統版本較低，暫不支援此功能。\n\n請升級到 iOS 16 或更高版本以使用此功能。';

  @override
  String get aiChatTitle => 'AI助手';

  @override
  String get aiChatClearHistory => '清除對話歷史';

  @override
  String get aiChatClearHistoryDialogTitle => '清除對話歷史';

  @override
  String get aiChatClearHistoryDialogContent => '清空後將移除這段聊天記錄，已記下的帳單會保留。';

  @override
  String get aiChatInputHint => '例如：買了杯咖啡35元';

  @override
  String get aiQuickCommandsTitle => '試試這些';

  @override
  String get agentSuggestionOverviewTitle => '本月收支';

  @override
  String get agentSuggestionOverviewPrompt => '總結本月收入、支出和結餘。';

  @override
  String get agentSuggestionCategoryTitle => '分類佔比';

  @override
  String get agentSuggestionCategoryPrompt => '本月一級分類支出佔比是多少？';

  @override
  String get aiQuickCommandsOpen => '開啟快捷指令';

  @override
  String get aiChatEmptyMessages => '目前沒有訊息';

  @override
  String get aiChatEmptyCurrentLedger => '目前帳本';

  @override
  String get aiChatEmptyStartTitle => '從一筆帳，或一個問題開始';

  @override
  String get aiChatEmptyStartDescription => '我會根據目前帳本回答，並在需要時請求你的授權。';

  @override
  String get aiChatEmptyMonthExpense => '本月支出';

  @override
  String get aiChatEmptyRecordedTransactions => '已記錄交易';

  @override
  String aiChatEmptyTransactionCount(int count) {
    return '$count 筆';
  }

  @override
  String get aiChatEmptyQuestionExample => '試著問：本月哪一項花費最多？';

  @override
  String get aiChatEmptyFirstTransactionTitle => '從今天的第一筆開始';

  @override
  String get aiChatEmptyFirstTransactionDescription => '直接告訴我金額和用途，我會幫你完成記帳。';

  @override
  String get aiChatEmptyFirstTransactionExample => '例如：午餐花了 28 元';

  @override
  String aiChatMessagesLoadFailed(String error) {
    return '載入失敗：$error';
  }

  @override
  String get aiChatThinking => '思考中...';

  @override
  String get aiChatHistoryCleared => '對話歷史已清空';

  @override
  String get aiChatCopy => '複製';

  @override
  String get aiChatCopied => '已複製到剪貼簿';

  @override
  String get aiChatDeleteMessageConfirm => '確定要刪除這條訊息嗎？';

  @override
  String get aiChatMessageDeleted => '訊息已刪除';

  @override
  String get aiChatUndone => '已撤銷';

  @override
  String get aiChatUndoFailed => '撤銷失敗';

  @override
  String get aiChatTransactionNotFound => '交易記錄不存在';

  @override
  String get aiChatOpenEditorFailed => '打開編輯頁面失敗';

  @override
  String get aiChatSendFailed => '發送失敗';

  @override
  String get agentRunFailed => 'AI 服務暫時無法使用，請稍後重試。';

  @override
  String get agentNativeToolsUnsupported => '目前模型可以進行一般對話，但不支援讀取或操作帳本所需的原生工具呼叫。請前往「設定 > AI 設定 > 服務供應商管理」切換模型或執行文字模型測試。';

  @override
  String get agentTurnTimedOut => 'AI 回應逾時，請稍後重試。';

  @override
  String get agentRecordIncomplete => '未識別到完整的記帳資訊，請補充金額和用途後重試。';

  @override
  String agentRecordCreated(int count) {
    return '已建立 $count 筆帳單。';
  }

  @override
  String get agentStepsExceeded => '這次操作步驟過多，請簡化後重試。';

  @override
  String agentExecutingTool(Object tool) {
    return '正在執行：$tool';
  }

  @override
  String agentToolCompleted(Object tool) {
    return '已完成：$tool';
  }

  @override
  String agentToolFailed(Object tool) {
    return '執行失敗：$tool';
  }

  @override
  String get agentToolQueryTransactions => '查詢交易';

  @override
  String get agentToolSpendingSummary => '彙總支出';

  @override
  String get agentToolTransactionSummary => '彙總交易';

  @override
  String get agentToolBudgetStatus => '查詢預算';

  @override
  String get agentToolRecurringTransactions => '查看週期帳單';

  @override
  String get agentToolRecordTransaction => '記錄交易';

  @override
  String get agentToolSaveMemory => '儲存記憶';

  @override
  String get agentToolForgetMemory => '遺忘記憶';

  @override
  String get agentPermissionsTitle => 'AI 助理權限';

  @override
  String get agentPermissionsIntro => '在這裡管理 AI 助理可以執行的操作。查詢類工具只會讀取資料，修改類工具會在執行前請求授權。';

  @override
  String get agentPermissionsReadOnlySection => '唯讀工具';

  @override
  String get agentPermissionsReadOnlySectionDescription => '查看帳本資訊，不會修改任何資料。';

  @override
  String get agentPermissionsWriteSection => '資料修改工具';

  @override
  String get agentPermissionsWriteSectionDescription => '會改變帳本或本機記憶，建議保持每次詢問。';

  @override
  String get agentPermissionsDefaultsActive => '所有工具都在使用預設政策';

  @override
  String agentPermissionsModifiedCount(int count) {
    return '已自訂 $count 項設定';
  }

  @override
  String get agentPermissionsRestoreDefaults => '恢復預設';

  @override
  String get agentPermissionsRestoreTitle => '恢復預設權限？';

  @override
  String get agentPermissionsRestoreDescription => '這會清除所有「一律允許」設定，並恢復每個工具的預設權限。';

  @override
  String get agentPermissionsRestoreConfirm => '恢復';

  @override
  String get agentPermissionAsk => '每次詢問';

  @override
  String get agentPermissionAlwaysAllow => '一律允許';

  @override
  String get agentPermissionWaiting => '等待你的授權';

  @override
  String get agentPermissionWriteFailed => '權限設定儲存失敗，請重試。';

  @override
  String get agentAuthorizationPersistenceFailed => '權限儲存失敗，本次操作仍依你的選擇處理。';

  @override
  String get agentToolQueryTransactionsDescription => '查看目前帳本內指定時間範圍的交易。';

  @override
  String get agentToolSpendingSummaryDescription => '彙總目前帳本在指定時間範圍內的支出。';

  @override
  String get agentToolTransactionSummaryDescription => '按類型、分類、標籤、帳戶或時間週期彙總目前帳本的交易。';

  @override
  String get agentToolBudgetStatusDescription => '查看目前帳本的預算狀態。';

  @override
  String get agentToolRecurringTransactionsDescription => '查看目前帳本啟用中的週期帳單。';

  @override
  String get agentToolRecordTransactionDescription => '根據你傳送的原始文字記錄一筆交易。';

  @override
  String get agentToolSaveMemoryDescription => '儲存你明確要求助理記住的內容。';

  @override
  String get agentToolForgetMemoryDescription => '刪除一條已儲存的本機記憶。';

  @override
  String get agentToolUnknownDescription => '執行本機 Agent 工具。';

  @override
  String get agentAuthorizationTitle => '允許 Agent 執行操作？';

  @override
  String agentAuthorizationCurrentLedger(int ledgerId) {
    return '帳本：目前帳本（ID $ledgerId）';
  }

  @override
  String get agentAuthorizationAllLedgers => '帳本：所有可存取的帳本';

  @override
  String get agentAuthorizationParameters => '本次會使用的資訊';

  @override
  String get agentAuthorizationNoParameters => '沒有需要顯示的參數。';

  @override
  String get agentAuthorizationSourceText => '原始記帳文字';

  @override
  String get agentAuthorizationTimeRange => '查詢時間範圍';

  @override
  String get agentAuthorizationSummaryTypes => '交易類型';

  @override
  String get agentAuthorizationSummaryGroupBy => '分組方式';

  @override
  String get agentAuthorizationCategoryIds => '分類編號';

  @override
  String get agentAuthorizationTagIds => '標籤編號';

  @override
  String get agentAuthorizationAccountIds => '帳戶編號';

  @override
  String get agentAuthorizationMemoryContent => '記憶內容';

  @override
  String get agentAuthorizationMemoryId => '記憶編號';

  @override
  String get agentAuthorizationDeny => '拒絕';

  @override
  String get agentAuthorizationAllowOnce => '本次允許';

  @override
  String get agentAuthorizationAlwaysAllow => '一律允許';

  @override
  String get billCardSuccess => '記帳成功';

  @override
  String get billCardUndone => '已撤銷';

  @override
  String get billCardAmount => '💰 金額';

  @override
  String get billCardCategory => '🏷️ 分類';

  @override
  String get billCardTime => '📅 時間';

  @override
  String get billCardNote => '📝 備註';

  @override
  String get billCardAccount => '💳 帳戶';

  @override
  String get billCardTransferAccounts => '🔁 轉帳帳戶';

  @override
  String get billCardType => '↕️ 類型';

  @override
  String get billCardExpense => '支出';

  @override
  String get billCardIncome => '收入';

  @override
  String get billCardTransfer => '轉帳';

  @override
  String get billCardCurrency => '💱 幣別';

  @override
  String get billCardTags => '🏷️ 標籤';

  @override
  String get billCardUndo => '撤銷';

  @override
  String get billCardEdit => '修改';

  @override
  String get donationTitle => '捐贈';

  @override
  String get donationSubtitle => '請我喝杯咖啡';

  @override
  String get donationEntrySubtitle => '支持應用持續開發';

  @override
  String get donationDescription => '說明';

  @override
  String get donationDescriptionDetail => '感謝您使用蜜蜂記帳！如果這個應用對您有幫助，歡迎請開發者喝杯咖啡作為鼓勵。您的支持是我持續改進的動力。';

  @override
  String get donationNoFeatures => '注：打賞不會解鎖任何功能，所有功能繼續完全免費。';

  @override
  String get donationNoProducts => '暫無可用商品';

  @override
  String get donationThankYouTitle => '感謝支持！';

  @override
  String donationThankYouMessage(String productName) {
    return '感謝您購買 $productName！您的支持對我意義重大，我會繼續努力改進蜜蜂記帳，讓它變得更好用！';
  }

  @override
  String get aiQuickCommandFinancialHealthTitle => '財務健康分析';

  @override
  String get aiQuickCommandFinancialHealthDesc => '分析收支平衡和儲蓄率';

  @override
  String get aiQuickCommandFinancialHealthPrompt => '請根據以下資料分析我的財務健康狀況：\n\n[monthlyStats]\n\n[recentTrends]\n\n請從收支平衡、儲蓄率、消費趨勢等角度給出專業分析和建議。請用繁體中文回覆。';

  @override
  String get aiQuickCommandMonthlyExpenseTitle => '本月支出總結';

  @override
  String get aiQuickCommandMonthlyExpenseDesc => '月度支出分析和建議';

  @override
  String get aiQuickCommandMonthlyExpensePrompt => '請根據以下資料總結我本月的支出情況：\n\n[monthlyStats]\n\n[categoryStats]\n\n請分析哪些分類佔比最高，並給出優化建議。請用繁體中文回覆。';

  @override
  String get aiQuickCommandCategoryAnalysisTitle => '分類佔比分析';

  @override
  String get aiQuickCommandCategoryAnalysisDesc => '分析各分類支出分佈';

  @override
  String get aiQuickCommandCategoryAnalysisPrompt => '請根據以下資料分析我的分類支出情況：\n\n[categoryStats]\n\n請指出是否存在不合理的支出比例，並給出優化建議。請用繁體中文回覆。';

  @override
  String get aiQuickCommandBudgetPlanningTitle => '預算規劃建議';

  @override
  String get aiQuickCommandBudgetPlanningDesc => '智能預算推薦';

  @override
  String get aiQuickCommandBudgetPlanningPrompt => '請根據以下資料幫我規劃合理的預算：\n\n[monthlyStats]\n\n[recentTrends]\n\n請給出各分類的具體預算金額和執行建議。請用繁體中文回覆。';

  @override
  String get aiQuickCommandAbnormalExpenseTitle => '異常支出提醒';

  @override
  String get aiQuickCommandAbnormalExpenseDesc => '識別異常消費';

  @override
  String get aiQuickCommandAbnormalExpensePrompt => '請根據以下資料檢查是否有異常支出：\n\n[recentTransactions]\n\n[monthlyStats]\n\n請識別出明顯高於平常的支出，並給出分析。請用繁體中文回覆。';

  @override
  String get aiQuickCommandSavingTipsTitle => '省錢小貼士';

  @override
  String get aiQuickCommandSavingTipsDesc => '個性化省錢建議';

  @override
  String get aiQuickCommandSavingTipsPrompt => '請根據以下資料給出實用的省錢建議：\n\n[categoryStats]\n\n[recentTrends]\n\n請給出3-5條具體可行的建議。請用繁體中文回覆。';

  @override
  String get billCardUnknownLedger => '未知帳本';

  @override
  String get aiPromptEditTitle => '提示詞編輯';

  @override
  String get aiPromptEditSubtitle => '自訂 AI 帳單識別提示詞';

  @override
  String get aiPromptAdvancedSettings => '進階設定';

  @override
  String get aiAdvancedSettingsDesc => '自訂帳單辨識提示詞';

  @override
  String get aiPromptEditEntry => '提示詞編輯';

  @override
  String get aiPromptEditEntryDesc => '自訂 AI 帳單識別提示詞，可分享給其他使用者';

  @override
  String get aiPromptVariables => '變數說明';

  @override
  String get aiPromptVariablesHint => '點擊展開檢視可用變數';

  @override
  String get aiPromptContent => '提示詞內容';

  @override
  String get aiPromptUnsaved => '未儲存';

  @override
  String get aiPromptInputHint => '輸入提示詞...';

  @override
  String get aiPromptPreview => '預覽';

  @override
  String get aiPromptSave => '儲存';

  @override
  String get aiPromptSaved => '提示詞已儲存';

  @override
  String get aiPromptResetDefault => '恢復預設';

  @override
  String get aiPromptResetConfirmTitle => '恢復預設';

  @override
  String get aiPromptResetConfirmMessage => '確定要恢復預設提示詞嗎？您的自訂內容將會遺失。';

  @override
  String get aiPromptPasted => '已貼上';

  @override
  String get aiPromptPreviewTitle => '提示詞預覽';

  @override
  String get aiPromptPreviewNote => '以上預覽使用範例資料替換變數，實際執行時會使用真實資料';

  @override
  String get aiPromptVarInputSource => '輸入來源描述，如「從以下支付帳單文字中」';

  @override
  String get aiPromptVarCurrentTime => '目前日期和時間，如「2025-01-15 14:30」';

  @override
  String get aiPromptVarCurrentDate => '目前日期，如「2025-01-15」';

  @override
  String get aiPromptVarOcrText => '使用者輸入的文字內容';

  @override
  String get aiPromptVarCategories => '支出和收入分類清單';

  @override
  String get aiPromptVarAccounts => '使用者的帳戶清單（可能為空）';

  @override
  String get aiModelTitle => '文字推理模型';

  @override
  String get aiVisionModelTitle => '視覺模型';

  @override
  String get aiModelFast => '快速';

  @override
  String get aiModelAccurate => '準確';

  @override
  String aiModelSwitched(String modelName) {
    return '已切換到 $modelName';
  }

  @override
  String get aiCustomBaseUrlHelper => '標準聊天補全API位址，例如 https://api.example.com/v1';

  @override
  String get aiTextModelTitle => '文字模型';

  @override
  String get aiAudioModelTitle => '語音模型';

  @override
  String get tagManageTitle => '標籤管理';

  @override
  String get tagManageSubtitle => '管理交易標籤';

  @override
  String get tagManageEmpty => '暫無標籤';

  @override
  String get tagManageEmptyHint => '點擊右上角新增標籤';

  @override
  String get tagManageGenerateDefault => '產生預設標籤';

  @override
  String get tagManageGenerateDefaultConfirm => '確定要產生預設標籤嗎？已有同名標籤不會被覆蓋。';

  @override
  String get tagManageGenerateDefaultSuccess => '預設標籤已產生';

  @override
  String get tagEditTitle => '編輯標籤';

  @override
  String get tagAddTitle => '新增標籤';

  @override
  String get tagNameLabel => '標籤名稱';

  @override
  String get tagNameHint => '請輸入標籤名稱';

  @override
  String get tagNameRequired => '標籤名稱不能為空';

  @override
  String get tagNameDuplicate => '標籤名稱已存在';

  @override
  String get tagColorLabel => '標籤顏色';

  @override
  String get tagCreateSuccess => '標籤建立成功';

  @override
  String get tagUpdateSuccess => '標籤更新成功';

  @override
  String get tagDeleteConfirmTitle => '刪除標籤';

  @override
  String tagDeleteConfirmMessage(String name) {
    return '確定要刪除標籤「$name」嗎？此操作不會影響已關聯的交易記錄。';
  }

  @override
  String get tagDeleteSuccess => '標籤已刪除';

  @override
  String get tagSelectTitle => '選擇標籤';

  @override
  String get tagSelectHint => '可多選';

  @override
  String get tagSelectCreateNew => '新建標籤';

  @override
  String get tagSelectOwnerManaged => '共享帳本標籤由所有者管理';

  @override
  String get tagSelectRecentlyUsed => '最近使用';

  @override
  String get tagSelectAllTags => '全部標籤';

  @override
  String tagTransactionCount(int count) {
    return '$count筆';
  }

  @override
  String get tagDetailTitle => '標籤詳情';

  @override
  String get tagDetailTotalCount => '交易筆數';

  @override
  String get tagDetailTotalExpense => '總支出';

  @override
  String get tagDetailTotalIncome => '總收入';

  @override
  String get tagDetailTransactionList => '關聯交易';

  @override
  String get tagDetailNoTransactions => '暫無關聯交易';

  @override
  String get tagDetailNoTransactionsHint => '使用此標籤的交易將在此顯示';

  @override
  String get tagNotFound => '標籤不存在';

  @override
  String get tagDefaultMeituan => '美團';

  @override
  String get tagDefaultEleme => '餓了麼';

  @override
  String get tagDefaultTaobao => '淘寶';

  @override
  String get tagDefaultJD => '京東';

  @override
  String get tagDefaultPDD => '拼多多';

  @override
  String get tagDefaultStarbucks => '星巴克';

  @override
  String get tagDefaultLuckin => '瑞幸咖啡';

  @override
  String get tagDefaultMcDonalds => '麥當勞';

  @override
  String get tagDefaultKFC => '肯德基';

  @override
  String get tagDefaultHema => '盒馬';

  @override
  String get tagDefaultSams => '山姆';

  @override
  String get tagDefaultCostco => 'Costco';

  @override
  String get tagDefaultBusinessTrip => '出差';

  @override
  String get tagDefaultTravel => '旅行';

  @override
  String get tagDefaultDining => '聚餐';

  @override
  String get tagDefaultOnlineShopping => '網購';

  @override
  String get tagDefaultDaily => '日常';

  @override
  String get tagDefaultReimbursement => '報銷';

  @override
  String get tagDefaultRefundable => '可退款';

  @override
  String get tagDefaultRefunded => '已退款';

  @override
  String get tagDefaultVoiceBilling => '語音記帳';

  @override
  String get tagDefaultImageBilling => '圖片記帳';

  @override
  String get tagDefaultCameraBilling => '拍照記帳';

  @override
  String get tagDefaultAiBilling => 'AI記帳';

  @override
  String get tagShare => '分享標籤';

  @override
  String get tagImport => '匯入標籤';

  @override
  String get tagClearUnused => '清理未使用';

  @override
  String tagShareSuccess(String path) {
    return '已儲存到 $path';
  }

  @override
  String get tagShareSubject => 'BeeCount 標籤配置';

  @override
  String get tagShareFailed => '分享失敗';

  @override
  String get tagImportInvalidFile => '請選擇 YAML 配置檔案';

  @override
  String get tagImportNoTags => '檔案中沒有標籤資料';

  @override
  String get tagImportModeTitle => '選擇匯入模式';

  @override
  String get tagImportModeMerge => '合併';

  @override
  String get tagImportModeMergeDesc => '保留現有標籤，新增不存在的';

  @override
  String get tagImportModeOverwrite => '覆蓋';

  @override
  String get tagImportModeOverwriteDesc => '清空未使用標籤後匯入';

  @override
  String get tagImportSuccess => '匯入成功';

  @override
  String get tagImportFailed => '匯入失敗';

  @override
  String get tagClearUnusedEmpty => '沒有未使用的標籤';

  @override
  String get tagClearUnusedTitle => '清理未使用標籤';

  @override
  String tagClearUnusedMessage(int count) {
    return '確定要刪除 $count 個未使用的標籤嗎？';
  }

  @override
  String tagClearUnusedSuccess(int count) {
    return '已刪除 $count 個標籤';
  }

  @override
  String get tagClearUnusedFailed => '清理失敗';

  @override
  String get homeSwitchLedger => '選擇帳本';

  @override
  String get homeManageLedgers => '管理帳本';

  @override
  String get budgetTitle => '預算管理';

  @override
  String get budgetShowOnHome => '在首頁顯示預算';

  @override
  String get budgetEmptyHint => '還沒有設定預算';

  @override
  String get budgetAddTotal => '新增總預算';

  @override
  String get budgetPeriodUnavailable => '當期未儲存預算';

  @override
  String get allocationTitle => '分類與分攤';

  @override
  String get allocationSplit => '拆分分類';

  @override
  String get allocationPayer => '付款人';

  @override
  String get allocationShare => '承擔人';

  @override
  String get allocationAuthor => '記帳人';

  @override
  String get allocationActual => '實付';

  @override
  String get allocationProportional => '退款按比例分配';

  @override
  String get allocationPriority => '退款優先沖減';

  @override
  String get allocationRule => '各組金額須分別等於實付，帳戶只扣款一次。相同姓名合併統計。';

  @override
  String get allocationInvalid => '請檢查分類和分攤，名稱不能重複，各組合計須等於實付。';

  @override
  String get allocationUnassigned => '未指定';

  @override
  String get backupPurpose => 'CSV 適合閱讀。ZIP 另含帳本備份，保留拆分、回款關係、歷史匯率和排除標記。備份不含登入憑據、同步佇列或 AI 對話。';

  @override
  String get backupVerify => '隔離試還原';

  @override
  String get backupVerified => '試還原已核對交易、帳戶餘額和回款關聯。目前帳本未改變。';

  @override
  String get backupFailed => '試還原未通過，請保留原資料。';

  @override
  String get backupPartial => '有檔案缺失，此備份不完整。';

  @override
  String get conflictReview => '核對同步衝突';

  @override
  String get conflictSubmitted => '本機提交';

  @override
  String get conflictCurrent => '目前版本';

  @override
  String get conflictKeep => '保留目前版本';

  @override
  String get conflictDraft => '保留為本機草稿';

  @override
  String get conflictApply => '重新套用勾選項';

  @override
  String get conflictHelp => '只勾選要找回的欄位。其他差異可保留在草稿中。';

  @override
  String get conflictStale => '版本已變更或有關聯款項，請重新核對。';

  @override
  String get conflictDiscard => '確認保留目前版本並移除此衝突草稿？';

  @override
  String get conflictMoney => '金額';

  @override
  String get conflictTime => '記帳時間';

  @override
  String get conflictNote => '備註';

  @override
  String get budgetProjectedExcess => '按目前速度預計超支';

  @override
  String get budgetNoPostings => '本期沒有相關支出';

  @override
  String get budgetReturned => '已退回';

  @override
  String get budgetUsageBasis => '按實付扣除回款，另排除待報銷和不計預算的支出。轉帳手續費計入淨支出，不佔預算。';

  @override
  String get backupVerifiedAt => '最近試還原';

  @override
  String get backupMissingList => '缺失檔案見壓縮檔中的 missing_files.csv。';

  @override
  String get backupCheckDetails => '試還原明細';

  @override
  String get budgetMonthlyBudget => '本月預算';

  @override
  String get budgetUsed => '已用';

  @override
  String get budgetRemaining => '剩餘';

  @override
  String get budgetReserveToggle => '預留本期週期支出';

  @override
  String get budgetReserved => '週期支出預留';

  @override
  String get budgetDisposable => '可支配';

  @override
  String get budgetReserveUnavailable => '暫時無法估算本期週期支出';

  @override
  String get budgetReserveDetails => '明細';

  @override
  String get budgetReserveTitle => '本期預留明細';

  @override
  String get budgetReservePending => '尚未入帳';

  @override
  String budgetReserveCount(int count) {
    return '共 $count 筆 · 合計';
  }

  @override
  String get budgetReserveTotal => '合計';

  @override
  String get budgetReserveEmpty => '本期沒有待入帳的週期支出';

  @override
  String get budgetReserveNoItems => '目前服務僅提供預留合計，暫時無法查看明細。';

  @override
  String budgetReserveDays(int days) {
    return '剩餘 $days 天（含今天）';
  }

  @override
  String budgetDaysRemaining(int days) {
    return '剩餘 $days 天';
  }

  @override
  String budgetDailyAvailable(String amount) {
    return '日均可用 $amount';
  }

  @override
  String get budgetCategoryBudgets => '分類預算';

  @override
  String get budgetEditTitle => '編輯預算';

  @override
  String get budgetAddTitle => '新增預算';

  @override
  String get budgetTypeTotalLabel => '總預算';

  @override
  String get budgetTypeCategoryLabel => '分類預算';

  @override
  String get budgetAmountLabel => '預算金額';

  @override
  String get budgetAmountHint => '請輸入預算金額';

  @override
  String get budgetCategoryLabel => '選擇分類';

  @override
  String get budgetCategoryHint => '請選擇預算分類';

  @override
  String get budgetStartDayLabel => '起始日';

  @override
  String get budgetPeriodLabel => '週期';

  @override
  String get budgetSaveSuccess => '預算儲存成功';

  @override
  String get budgetDeleteConfirm => '確定刪除此預算？';

  @override
  String get budgetDeleteSuccess => '預算已刪除';

  @override
  String get attachmentAdd => '添加圖片';

  @override
  String get attachmentTakePhoto => '拍照';

  @override
  String get attachmentChooseFromGallery => '從相簿選擇';

  @override
  String get attachmentMaxReached => '已達到最大附件數量';

  @override
  String get attachmentDeleteConfirm => '確定刪除此附件？';

  @override
  String attachmentCount(int count) {
    return '$count張圖片';
  }

  @override
  String get commonDeleted => '已刪除';

  @override
  String get attachmentExportTitle => '匯出附件';

  @override
  String get attachmentExportSubtitle => '將所有附件打包匯出為壓縮檔案';

  @override
  String get attachmentImportTitle => '匯入附件';

  @override
  String get attachmentImportSubtitle => '從壓縮檔案匯入附件';

  @override
  String get attachmentExportEmpty => '沒有附件需要匯出';

  @override
  String attachmentExportProgress(int current, int total) {
    return '正在匯出附件 ($current/$total)';
  }

  @override
  String attachmentExportProgressDetail(int attachmentCount, int iconCount, int current, int total) {
    return '正在匯出 $attachmentCount 個附件 + $iconCount 個圖標 ($current/$total)';
  }

  @override
  String get attachmentExportSuccess => '附件匯出成功';

  @override
  String attachmentExportSavedTo(String path) {
    return '已儲存到: $path';
  }

  @override
  String get attachmentImportConflictStrategy => '衝突處理策略';

  @override
  String get attachmentImportConflictSkip => '跳過已存在的附件';

  @override
  String get attachmentImportConflictOverwrite => '覆蓋已存在的附件';

  @override
  String attachmentImportProgress(int current, int total) {
    return '正在匯入附件 ($current/$total)';
  }

  @override
  String attachmentImportResult(int imported, int skipped, int overwritten, int failed) {
    return '匯入 $imported 張，跳過 $skipped 張，覆蓋 $overwritten 張，失敗 $failed 張';
  }

  @override
  String get attachmentImportFailed => '附件匯入失敗';

  @override
  String attachmentArchiveInfo(int count, String date) {
    return '$count 個附件，匯出於 $date';
  }

  @override
  String get attachmentStartImport => '開始匯入';

  @override
  String get attachmentPreview => '預覽附件';

  @override
  String attachmentPreviewSubtitle(int count) {
    return '共 $count 張圖片';
  }

  @override
  String get attachmentPreviewEmpty => '暫無附件';

  @override
  String get attachmentExportPreviewTitle => '匯出預覽';

  @override
  String get attachmentImportPreviewTitle => '匯入預覽';

  @override
  String get shortcutsGuide => '快捷指令';

  @override
  String get shortcutsGuideDesc => '快速開啟語音、拍照等記帳方式';

  @override
  String get shortcutsIntroTitle => '快速記帳';

  @override
  String get shortcutsIntroDesc => '使用快捷指令，可以在桌面直接開啟語音記帳、拍照記帳等功能，無需先開啟 App。';

  @override
  String get availableShortcuts => '可用快捷指令';

  @override
  String get shortcutVoice => '語音記帳';

  @override
  String get shortcutVoiceDesc => '透過語音快速記錄帳單';

  @override
  String get shortcutImage => '圖片記帳';

  @override
  String get shortcutImageDesc => '從相簿選擇圖片識別帳單';

  @override
  String get shortcutCamera => '拍照記帳';

  @override
  String get shortcutCameraDesc => '拍照識別帳單';

  @override
  String get shortcutNewExpense => '快捷記支出';

  @override
  String get shortcutNewExpenseDesc => '直接打開支出記帳頁面';

  @override
  String get shortcutNewIncome => '快捷記收入';

  @override
  String get shortcutNewIncomeDesc => '直接打開收入記帳頁面';

  @override
  String get shortcutNewTransfer => '快捷記轉帳';

  @override
  String get shortcutNewTransferDesc => '直接打開轉帳記帳頁面';

  @override
  String get shortcutUrlCopied => '連結已複製到剪貼簿';

  @override
  String get howToAddShortcut => '如何新增快捷指令';

  @override
  String get iosShortcutStep1 => '開啟「捷徑」App';

  @override
  String get iosShortcutStep2 => '點擊右上角「+」新建捷徑';

  @override
  String get iosShortcutStep3 => '加入「開啟 URL」動作';

  @override
  String get iosShortcutStep4 => '貼上上方複製的連結（如 beecount://voice）';

  @override
  String get iosShortcutStep5 => '儲存後，可加入桌面使用';

  @override
  String get androidShortcutStep1 => '下載支援建立捷徑的應用程式（如 Shortcut Maker）';

  @override
  String get androidShortcutStep2 => '選擇「URL 捷徑」';

  @override
  String get androidShortcutStep3 => '貼上上方複製的連結（如 beecount://voice）';

  @override
  String get androidShortcutStep4 => '設定圖示和名稱後加入桌面';

  @override
  String get shortcutsTip => '小提示';

  @override
  String get shortcutsTipDesc => '快捷指令需要搭配 AI 功能使用。請確保已開啟智慧識別並設定好 API Key。';

  @override
  String get shortcutOpenShortcutsApp => '開啟捷徑 App';

  @override
  String get shortcutAutoAdd => '自動記帳介面';

  @override
  String get shortcutAutoAddDesc => '透過 URL 參數自動建立帳單，適合與快捷指令、自動化工具配合使用。';

  @override
  String get shortcutAutoAddExample => '範例連結：';

  @override
  String get shortcutAutoAddParams => '支援的參數：';

  @override
  String get shortcutParamAmount => '金額（必填）';

  @override
  String get shortcutParamType => '類型：expense（支出）/ income（收入）/ transfer（轉帳）';

  @override
  String get shortcutParamCategory => '分類名稱（需與App中已有分類相符）';

  @override
  String get shortcutParamNote => '備註';

  @override
  String get shortcutParamAccount => '帳戶名稱（需與App中已有帳戶相符）';

  @override
  String get shortcutParamTags => '標籤（多個用逗號分隔）';

  @override
  String get shortcutParamDate => '日期（ISO格式，如 2024-01-15）';

  @override
  String get quickActionImage => '圖片記帳';

  @override
  String get quickActionCamera => '拍照記帳';

  @override
  String get quickActionVoice => '語音記帳';

  @override
  String get quickActionAiChat => 'AI 小助手';

  @override
  String get calendarTitle => '日曆';

  @override
  String get recordingDayBeforeYesterday => '前天';

  @override
  String get recordingAddTime => '新增時間';

  @override
  String get recordingDateOnly => '僅保留日期';

  @override
  String get recordingDateTime => '日期與時間';

  @override
  String get recordingSwitchLedger => '切換帳本';

  @override
  String get recordingSaveNextShort => '再記';

  @override
  String get recordingLedgerCurrencyChange => '新帳本的本位幣不同，切換後需要重新填寫金額和相關費用。日期、備註和附件會保留。';

  @override
  String get recordingLedgerAmountReset => '帳本幣別已變更，請重新輸入金額。';

  @override
  String get recordingLedgerCheckFields => '部分分類、帳戶或標籤在此帳本無法使用，請檢查並重新選擇。';

  @override
  String get recordingLedgerSwitchFailed => '無法切換帳本，已保留輸入。';

  @override
  String get calendarToday => '今天';

  @override
  String get calendarNoTransactions => '當天無交易';

  @override
  String get calendarAddTransaction => '在該日記帳';

  @override
  String get calendarAddTransactionTooltip => '新增該日記帳';

  @override
  String get commonUncategorized => '未分類';

  @override
  String get commonSaved => '已儲存';

  @override
  String get aiProviderManageTitle => '服務商管理';

  @override
  String get aiProviderManageSubtitle => '管理AI服務商設定';

  @override
  String get aiProviderAdd => '新增服務商';

  @override
  String get aiProviderBuiltIn => '內建';

  @override
  String get aiProviderEmpty => '暫無服務商設定';

  @override
  String get aiProviderNoApiKey => '未設定 API Key';

  @override
  String get aiProviderTapToEdit => '點擊編輯';

  @override
  String get aiProviderDeleteTitle => '刪除服務商';

  @override
  String aiProviderDeleteConfirm(String name) {
    return '確定刪除服務商「$name」嗎？使用該服務商的能力將自動切換到預設服務商。';
  }

  @override
  String get aiProviderDeleted => '服務商已刪除';

  @override
  String get aiProviderEditTitle => '編輯服務商';

  @override
  String get aiProviderAddTitle => '新增服務商';

  @override
  String get aiProviderBasicInfo => '基本資訊';

  @override
  String get aiProviderName => '服務商名稱';

  @override
  String get aiProviderNameHint => '如：矽基流動、DeepSeek';

  @override
  String get aiProviderNameRequired => '請輸入服務商名稱';

  @override
  String get aiProviderBaseUrlRequired => '請輸入 Base URL';

  @override
  String get aiProviderModels => '模型設定';

  @override
  String get aiProviderModelsHint => '留空的能力將無法使用該服務商';

  @override
  String get aiCapabilityText => '文字';

  @override
  String get aiCapabilityVision => '視覺';

  @override
  String get aiCapabilitySpeech => '語音';

  @override
  String get aiCapabilitySelectTitle => '能力綁定';

  @override
  String get aiCapabilitySelectSubtitle => '為每個AI能力選擇服務商';

  @override
  String get aiCapabilityTextChat => '文字對話';

  @override
  String get aiCapabilityTextChatDesc => '用於AI對話和文字帳單提取';

  @override
  String get aiCapabilityImageUnderstand => '圖片理解';

  @override
  String get aiCapabilityImageUnderstandDesc => '用於圖片帳單識別';

  @override
  String get aiCapabilitySpeechToText => '語音轉文字';

  @override
  String get aiCapabilitySpeechToTextDesc => '用於語音記帳';

  @override
  String get aiProviderTestRun => '點擊測試';

  @override
  String get aiProviderTestRunning => '測試中...';

  @override
  String get aiProviderTestSuccess => '測試通過';

  @override
  String get aiProviderTestFailed => '測試失敗';

  @override
  String get aiProviderTestAll => '一鍵測試全部';

  @override
  String get aiProviderTestAllRetry => '重新測試';

  @override
  String get aiModelInputHelper => '留空則使用預設模型';

  @override
  String get syncPreviewTitle => '同步預覽';

  @override
  String get syncPreviewSelectAll => '全選';

  @override
  String get syncPreviewDeselectAll => '取消全選';

  @override
  String get syncPreviewAdded => '新增';

  @override
  String get syncPreviewModified => '修改';

  @override
  String get syncPreviewDeleted => '刪除';

  @override
  String syncPreviewAddedCount(int count) {
    return '新增 $count 條';
  }

  @override
  String syncPreviewModifiedCount(int count) {
    return '修改 $count 條';
  }

  @override
  String syncPreviewDeletedCount(int count) {
    return '刪除 $count 條';
  }

  @override
  String syncPreviewApply(int count) {
    return '套用 $count 項';
  }

  @override
  String get syncPreviewEmpty => '雲端資料與本機一致，無需同步';

  @override
  String get syncPreviewOldFormat => '雲端資料格式較舊，將執行全量替換';

  @override
  String get syncPreviewOldFormatMessage => '雲端資料不包含同步標識，無法逐條對比。將清空當前帳本資料並從雲端重新匯入。';

  @override
  String syncPreviewApplied(int count) {
    return '已套用 $count 項變更';
  }

  @override
  String get cloudSyncGuideTitle => '雲端同步使用指南';

  @override
  String get cloudSyncGuideGotIt => '我知道了';

  @override
  String get cloudSyncGuideHowItWorks => '運作原理';

  @override
  String get cloudSyncGuideHowItem1 => '上傳：將當前帳本的全部資料打包上傳至雲端，覆蓋雲端舊資料';

  @override
  String get cloudSyncGuideHowItem2 => '下載：從雲端拉取資料，與本機逐條比對差異，您可以選擇要同步哪些變更';

  @override
  String get cloudSyncGuideHowItem3 => '雲端始終只儲存最後一次上傳的完整快照，不保留歷史版本';

  @override
  String get cloudSyncGuideCorrect => '正確的使用方式';

  @override
  String get cloudSyncGuideCorrectItem1 => '同一時間只在一台裝置上記帳，完成後上傳';

  @override
  String get cloudSyncGuideCorrectItem2 => '切換裝置前，先在新裝置上下載同步';

  @override
  String get cloudSyncGuideCorrectItem3 => '下載時仔細查看預覽，確認每條變更再套用';

  @override
  String get cloudSyncGuideCorrectItem4 => '養成「編輯→上傳→切換裝置→下載→編輯」的習慣';

  @override
  String get cloudSyncGuideWrong => '應避免的用法';

  @override
  String get cloudSyncGuideWrongItem1 => '兩台裝置同時編輯同一帳本，後上傳的會覆蓋先上傳的改動';

  @override
  String get cloudSyncGuideWrongItem2 => '上傳後立刻在另一台裝置下載，檔案服務可能有數秒到數分鐘的同步延遲，請稍候再試';

  @override
  String get cloudSyncGuideWrongItem3 => '長時間不同步後一次性下載大量變更，容易遺漏需要處理的差異';

  @override
  String get cloudSyncGuideLimitations => '已知限制';

  @override
  String get cloudSyncGuideLimitItem1 => '非即時同步：需手動點擊上傳和下載';

  @override
  String get cloudSyncGuideLimitItem2 => '無衝突合併：不會自動合併兩端的修改，以最後上傳的為準';

  @override
  String get cloudSyncGuideLimitItem3 => '檔案服務延遲：上傳後雲端檔案可能需要數秒到數分鐘才能被其他裝置讀取，取決於您使用的雲端服務';

  @override
  String get cloudSyncGuideLimitItem4 => '不含附件：交易的圖片附件不參與同步，需透過資料管理單獨匯出';

  @override
  String get mineMultiDeviceSyncTitle => '多裝置同步';

  @override
  String get mineMultiDeviceSyncSubtitle => '進入頁面時自動檢查雲端變更';

  @override
  String get appLockTitle => '應用鎖';

  @override
  String get appLockDesc => 'PIN碼與生物辨識保護隱私';

  @override
  String get appLockEnable => '啟用應用鎖';

  @override
  String get appLockEnableDesc => '啟動和切回應用時需要驗證身份';

  @override
  String get appLockSetPin => '設定密碼';

  @override
  String get appLockChangePin => '修改密碼';

  @override
  String get appLockVerifyPin => '驗證密碼';

  @override
  String get appLockVerifyCurrentPin => '請輸入當前密碼';

  @override
  String get appLockSetNewPin => '請設定新密碼';

  @override
  String get appLockConfirmPin => '請再次輸入密碼';

  @override
  String get appLockEnterPin => '請輸入密碼';

  @override
  String get appLockIncorrectPin => '密碼錯誤，請重試';

  @override
  String get appLockMismatch => '兩次密碼不一致，請重新設定';

  @override
  String get appLockPinSetSuccess => '密碼設定成功';

  @override
  String get appLockDisabled => '應用鎖已關閉';

  @override
  String get appLockBiometric => '生物辨識解鎖';

  @override
  String get appLockBiometricDesc => '使用Face ID或指紋快速解鎖';

  @override
  String get appLockBiometricReason => '請驗證身份以解鎖蜜蜂記帳';

  @override
  String get appLockTimeout => '自動鎖定時間';

  @override
  String get appLockTimeoutImmediate => '立即';

  @override
  String get appLockTimeout1Min => '1分鐘後';

  @override
  String get appLockTimeout5Min => '5分鐘後';

  @override
  String get appLockTimeout15Min => '15分鐘後';

  @override
  String get creditCardSettings => '信用卡設定';

  @override
  String get accountTabValuation => '估值帳戶';

  @override
  String get creditCardDaysRequired => '請選擇帳單日和還款日';

  @override
  String get creditLimit => '信用額度';

  @override
  String get creditLimitHint => '請輸入信用額度';

  @override
  String get billingDay => '帳單日';

  @override
  String get paymentDueDay => '還款日';

  @override
  String get creditUsed => '已用額度';

  @override
  String get creditAvailable => '可用額度';

  @override
  String get creditCardOwed => '待還款';

  @override
  String dayOfMonth(int day) {
    return '每月$day日';
  }

  @override
  String get creditCardReminderTitle => '還款提醒';

  @override
  String get creditCardReminderDesc => '首頁持續提醒，上午 10 點傳送通知';

  @override
  String get creditCardReminderPaid => '已還款';

  @override
  String get creditCardReminderOnDueDay => '到期日';

  @override
  String creditCardReminderDaysBefore(int days) {
    return '提前$days天';
  }

  @override
  String get creditCardInitialBalanceHint => '目前欠款（填負數）';

  @override
  String get selectDay => '選擇日期';

  @override
  String get accountBankName => '開戶行';

  @override
  String get accountBankNameHint => '例如：工商銀行';

  @override
  String get accountCardLastFour => '卡號後四位';

  @override
  String get accountCardLastFourHint => '例如：1234';

  @override
  String get accountNote => '備註';

  @override
  String get accountNoteHint => '新增備註資訊';

  @override
  String get accountMetaInfo => '帳戶資訊';

  @override
  String get accountBalanceTrend => '餘額趨勢';

  @override
  String get accountCategoryBreakdown => '分類統計';

  @override
  String get accountCategoryExpense => '支出';

  @override
  String get accountCategoryIncome => '收入';

  @override
  String get accountNoMoreData => '沒有更多資料了';

  @override
  String get totalAssets => '總資產';

  @override
  String get totalLiabilities => '總負債';

  @override
  String get assetAccounts => '資產帳戶';

  @override
  String get liabilityAccounts => '負債帳戶';

  @override
  String get assetComposition => '資產構成';

  @override
  String get accountTypeInvestment => '投資理財';

  @override
  String get accountTypeLoan => '貸款';

  @override
  String get accountTypeReceivable => '應收款';

  @override
  String get accountTypeRealEstate => '不動產';

  @override
  String get accountTypeVehicle => '車輛';

  @override
  String get accountTypeInsurance => '保險';

  @override
  String get accountTypeSocialFund => '公積金/社保';

  @override
  String get valuationCurrentValue => '當前估值';

  @override
  String get valuationCurrentDebt => '當前欠款';

  @override
  String get valuationUpdateValue => '更新估值';

  @override
  String get valuationUpdateDebt => '更新欠款';

  @override
  String valuationLastUpdated(String date) {
    return '上次更新: $date';
  }

  @override
  String get valuationAccountHint => '請輸入當前估值';

  @override
  String get valuationDebtHint => '請輸入當前欠款金額';

  @override
  String get accountGroupTradable => '日常帳戶';

  @override
  String get accountGroupValuation => '資產/負債';

  @override
  String creditCardBillingInfo(int billingDay, int paymentDueDay) {
    return '每月$billingDay日出帳 · $paymentDueDay日還款';
  }

  @override
  String creditCardDaysUntilPayment(int days) {
    return '距還款日還有$days天';
  }

  @override
  String get creditCardPaymentDueToday => '今天是還款日';

  @override
  String get creditCardQuickRepay => '記一筆還款';

  @override
  String get budgetManagement => '預算管理';

  @override
  String get budgetManagementDesc => '設置月度預算，控制支出';

  @override
  String get budgetSetupHint => '設置預算，輕鬆掌控每月開支';

  @override
  String get budgetSetupAction => '去設置';

  @override
  String get cloudSyncRestorePending => '正在還原雲端資料，已暫停上傳。請稍後重試同步。';

  @override
  String cloudSyncPageFailed(int changeId) {
    return '同步未完成，變更 #$changeId 未能儲存。已保留進度，請重試。';
  }

  @override
  String cloudSyncPushConflicts(int count) {
    return '發現 $count 項版本衝突。';
  }

  @override
  String cloudSyncPushUnconfirmed(int count) {
    return '$count 項變更尚未得到確認，已保留待傳。';
  }

  @override
  String get syncHealthTitle => '同步狀態';

  @override
  String get cloudSyncHelpTitle => '同步說明 · 為什麼有時同步不動？';

  @override
  String get cloudSyncHelpModesTitle => '三種同步方式';

  @override
  String get cloudSyncHelpModesBody => '• 增量同步（日常自動）：記一筆 / 改一筆後，只把這條變化自動上傳下載，快、無需手動操作 —— 平時一直在跑的就是它。\n• 全量上傳：首次開啟雲同步、或雲端還沒有這個帳本的資料時，把本機全部資料一次性推上雲。\n• 全量下載：換新裝置、重裝、或本機為空時，從雲端把全部資料拉下來。';

  @override
  String get cloudSyncHelpWhenFullTitle => '什麼時候才會走全量？';

  @override
  String get cloudSyncHelpWhenFullBody => '全量只在某一端資料為空時才會自動觸發（首次開啟雲同步 / 換新裝置 / 重裝 / 清空了本機或雲端資料）。只要兩端都有資料，之後一直走增量，不會無故重來。想強制重新全量同步，得先清空對應端的資料。';

  @override
  String get cloudSyncHelpStuckTitle => '為什麼有時同步不動 / 卡住';

  @override
  String get cloudSyncHelpStuckBody => '• 全量上傳 / 下載不支援斷點續傳：中途斷網、或 App 被切到背景被系統清掉，會從頭重來，不會接著傳。資料多時請用穩定網路（建議 Wi-Fi）耐心等它跑完，別中途切走。\n• 增量同步是斷點安全的，日常同步不受影響。';

  @override
  String get cloudSyncHelpTroubleshootTitle => '排查辦法';

  @override
  String get cloudSyncHelpTroubleshootBody => '• 先在本頁下拉做一次「深度檢測」，對比本機與雲端差異。\n• 仍有問題，去「日誌中心」查看同步日誌（含失敗原因），方便回報。';

  @override
  String get cloudSyncHelpOpenLogCenter => '開啟日誌中心';

  @override
  String syncHealthCheckFailed(String msg) {
    return '檢測失敗：$msg';
  }

  @override
  String get syncHealthHasDiff => '本機與雲端資料仍有差異';

  @override
  String get syncHealthInSync => '本地與雲端一致';

  @override
  String get syncHealthGroupCurrentLedger => '當前帳本';

  @override
  String get syncHealthGroupAll => '全部帳本';

  @override
  String get syncHealthRowTx => '交易';

  @override
  String get syncHealthRowAttachment => '附件';

  @override
  String get syncHealthRowCategoryIcon => '分類圖示';

  @override
  String get syncHealthRowBudget => '預算';

  @override
  String get syncHealthRowAccount => '帳戶';

  @override
  String get syncHealthRowCategory => '分類';

  @override
  String get syncHealthRowTag => '標籤';

  @override
  String get syncHealthRowUnpushed => '未推送變更';

  @override
  String syncHealthRecentConflicts(int count) {
    return '有 $count 項近期衝突或已保留的草稿，點此核對。';
  }

  @override
  String syncHealthValue(int local, int remote) {
    return '本地 $local · 雲端 $remote';
  }

  @override
  String syncHealthValueRemoteMissing(int local) {
    return '本地 $local · 雲端 —';
  }

  @override
  String get twofaChallengeTitle => '二次驗證';

  @override
  String get twofaMethodTotp => '動態碼';

  @override
  String get twofaMethodRecovery => '恢復碼';

  @override
  String get twofaTotpHint => '請輸入 authenticator app(Google Authenticator / 1Password / Authy 等)上的 6 位動態碼。';

  @override
  String get twofaRecoveryHint => '請輸入啟用 2FA 時保存的恢復碼(如 abcd-efgh),每個碼只能使用一次。';

  @override
  String get twofaTotpInputPlaceholder => '輸入 6 位動態碼';

  @override
  String get twofaRecoveryInputPlaceholder => '輸入恢復碼';

  @override
  String twofaCountdown(String time) {
    return '剩餘時間 $time';
  }

  @override
  String get twofaVerifyButton => '驗證';

  @override
  String get twofaStatusTitle => '二次驗證';

  @override
  String get twofaStatusEnabled => '已啟用 ✓';

  @override
  String get twofaStatusDisabled => '未啟用';

  @override
  String twofaStatusEnabledAt(String date) {
    return '啟用於 $date';
  }

  @override
  String get twofaStatusManageHint => '請前往 Web 端管理(啟用 / 禁用 / 重新生成恢復碼)';

  @override
  String get twofaStatusOpenWeb => '前往 Web 端啟用 →';

  @override
  String get sharedRoleOwner => '所有者';

  @override
  String get sharedRoleEditor => '編輯者';

  @override
  String get sharedRoleViewer => '查看者';

  @override
  String get commonCopied => '已複製';

  @override
  String get commonRemove => '移除';

  @override
  String get sharedJoinPageTitle => '加入共享帳本';

  @override
  String get sharedJoinPageSubtitle => '輸入邀請碼或點擊對方分享的連結';

  @override
  String get sharedJoinEnterCode => '輸入邀請碼';

  @override
  String get sharedJoinEnterCodeHint => '邀請碼 6 位,全大寫字母數字。也可直接點擊邀請方分享的短連結跳過此步。';

  @override
  String get sharedJoinPreviewButton => '驗證邀請碼';

  @override
  String get sharedJoinAcceptButton => '加入帳本';

  @override
  String sharedJoinInvitedBy(String name) {
    return '$name 邀請你加入';
  }

  @override
  String sharedJoinRoleLine(String role) {
    return '角色:$role';
  }

  @override
  String sharedJoinExpiresInMinutes(int n) {
    return '有效期還剩 $n 分鐘';
  }

  @override
  String sharedJoinExpiresInHours(int n) {
    return '有效期還剩 $n 小時';
  }

  @override
  String sharedJoinExpiresInDays(int n) {
    return '有效期還剩 $n 天';
  }

  @override
  String sharedJoinSuccess(String name) {
    return '已加入「$name」';
  }

  @override
  String get sharedJoinCodeFormatError => '邀請碼格式不對,請輸入 6 位字母數字';

  @override
  String get sharedJoinInvalidOrExpired => '邀請碼無效或已過期,請向邀請人索取新碼';

  @override
  String get sharedJoinAlreadyMember => '你已經是該帳本成員';

  @override
  String get sharedJoinMemberLimit => '該帳本成員已滿,請聯絡帳本所有者';

  @override
  String get sharedInvitePageTitle => '邀請新成員';

  @override
  String get sharedInviteFormRole => '角色';

  @override
  String get sharedInviteFormExpiry => '有效期';

  @override
  String sharedInviteExpiryHours(int n) {
    return '$n 小時';
  }

  @override
  String sharedInviteExpiryDays(int n) {
    return '$n 天';
  }

  @override
  String get sharedInviteGenerate => '生成邀請碼';

  @override
  String get sharedInviteGenerateAnother => '生成另一個邀請碼';

  @override
  String get sharedInviteCopyCode => '複製邀請碼';

  @override
  String get sharedInviteCopyLink => '複製連結';

  @override
  String get sharedInviteShareLink => '分享給好友';

  @override
  String sharedInviteExpiresAt(String dt) {
    return '邀請將在 $dt 失效';
  }

  @override
  String get sharedInviteWarning => '⚠️ 不要把邀請碼發到公開群 / 朋友圈。拿到碼的任何人都可加入帳本;洩漏後請到成員管理頁撤銷並重新生成。';

  @override
  String get sharedInviteInstruction => '把邀請碼或短連結發給對方。對方裝上 BeeCount 後,點擊連結或在「我的 → 加入共享帳本」輸入碼即可加入。';

  @override
  String sharedInviteShareText(String ledger, String code, String url) {
    return '邀請你加入 BeeCount 共享帳本「$ledger」\n\n邀請碼:$code\n連結:$url\n\n點擊連結或在 BeeCount → 我的 → 加入共享帳本輸入此碼即可。';
  }

  @override
  String get sharedMembersPageTitle => '成員管理';

  @override
  String get sharedMembersYou => '你';

  @override
  String get sharedMembersInviteCta => '邀請新成員';

  @override
  String get sharedMembersLeaveCta => '退出帳本';

  @override
  String get sharedMembersLeaveTitle => '退出帳本';

  @override
  String sharedMembersLeaveConfirm(String name) {
    return '退出「$name」後將無法再訪問其中的交易。確定繼續嗎?';
  }

  @override
  String get sharedMembersLeaveDone => '已退出帳本';

  @override
  String get sharedMembersRemoveTitle => '移除成員';

  @override
  String get sharedMembersRemoveCta => '移除該成員';

  @override
  String sharedMembersRemoveConfirm(String name) {
    return '確定移除 $name?ta 將立即失去對該帳本的訪問。';
  }

  @override
  String get sharedMembersRemoved => '已移除成員';

  @override
  String get sharedMembersTransferTitle => '轉讓所有權';

  @override
  String get sharedMembersTransferTo => '轉讓給該成員';

  @override
  String sharedMembersTransferConfirm(String name) {
    return '把帳本所有權轉給 $name?你將變為編輯者,無法再邀請人 / 改帳本名 / 刪帳本。';
  }

  @override
  String get sharedMembersTransferConfirmCta => '確認轉讓';

  @override
  String get sharedMembersTransferDone => '已轉讓所有權';

  @override
  String sharedTxRecordedBy(String name) {
    return '$name 記的';
  }

  @override
  String sharedTxCreatedBy(String name) {
    return '$name 建立';
  }

  @override
  String sharedTxEditedBy(String name) {
    return '$name 最後編輯';
  }

  @override
  String sharedTxCreatedAndEditedBy(String name) {
    return '$name 建立並編輯';
  }

  @override
  String get sharedRequiresCloudSync => '請先啟用雲端同步';

  @override
  String get sharedMembersStatsTitle => '成員收支';

  @override
  String get sharedMembersStatsEmpty => '本期暫無記帳';

  @override
  String get sharedMembersStatsLoading => '載入中…';

  @override
  String get sharedMembersStatsIncome => '總收入';

  @override
  String get sharedMembersStatsExpense => '總支出';

  @override
  String sharedMembersStatsTxCount(int count) {
    return '$count筆';
  }

  @override
  String get maintenanceOrphanCleanupTitle => '資料清理';

  @override
  String get maintenanceOrphanCleanupSubtitle => '檢查並清理本地孤兒資料';

  @override
  String get maintenanceOrphanRescan => '重新掃描';

  @override
  String get maintenanceOrphanEmpty => '本地資料乾淨,未發現孤兒資料';

  @override
  String get maintenanceOrphanGroupDb => '資料庫孤兒';

  @override
  String get maintenanceOrphanGroupFile => '磁碟檔案孤兒';

  @override
  String get maintenanceOrphanGroupSync => '同步狀態孤兒';

  @override
  String maintenanceOrphanSummary(int count) {
    return '發現 $count 項異常';
  }

  @override
  String maintenanceOrphanSummarySize(String size) {
    return '可釋放空間約 $size';
  }

  @override
  String get maintenanceOrphanSelectAll => '全選';

  @override
  String get maintenanceOrphanDeselectAll => '取消全選';

  @override
  String get maintenanceOrphanDeleteOne => '刪除此項';

  @override
  String maintenanceOrphanSelectedHint(int count) {
    return '已選 $count 項';
  }

  @override
  String get maintenanceOrphanCleanSelected => '清理已選';

  @override
  String get maintenanceOrphanConfirmTitle => '確認清理';

  @override
  String maintenanceOrphanConfirmDeleteOne(String title) {
    return '確定清理「$title」嗎？操作不可撤銷。';
  }

  @override
  String maintenanceOrphanConfirmDeleteBatch(int count) {
    return '確定清理選中的 $count 項嗎？操作不可撤銷。';
  }

  @override
  String maintenanceOrphanCleanSuccess(int count) {
    return '已清理 $count 項';
  }

  @override
  String maintenanceOrphanCleanPartial(int ok, int fail) {
    return '成功 $ok 項,失敗 $fail 項';
  }

  @override
  String get syncProgressTitle => '正在同步';

  @override
  String syncProgressCount(int applied, int total) {
    return '$applied / $total 條';
  }

  @override
  String get exchangeRatePageTitle => '匯率管理';

  @override
  String get exchangeRateEntrySubtitle => '自動取得匯率，支援手動修正';

  @override
  String get baseCurrencyLabel => '主幣種';

  @override
  String get rateSourceAuto => '自動';

  @override
  String get rateSourceManual => '手動';

  @override
  String rateUpdatedAt(String date) {
    return '$date 更新';
  }

  @override
  String get rateNotFetched => '未取得';

  @override
  String get rateTapToSet => '點擊手動設定';

  @override
  String get rateEditTitle => '編輯匯率';

  @override
  String rateInverseHint(String base, String rate, String quote) {
    return '反向參考:1 $base ≈ $rate $quote';
  }

  @override
  String get rateResetToAuto => '恢復自動';

  @override
  String get rateRefreshSuccess => '匯率已更新';

  @override
  String get rateRefreshFailed => '取得失敗,可手動設定匯率';

  @override
  String get ratesEmptyHint => '給帳戶設定不同幣種後,這裡會出現可管理的匯率';

  @override
  String get rateDisclaimer => '資料來源:開源匯率資料,每日更新;折算僅供參考,可能與銀行實際牌價有差異。';

  @override
  String convertedNetWorth(String currency) {
    return '淨資產(折$currency)';
  }

  @override
  String convertedFootnote(String date) {
    return '按 $date 匯率折算,點擊管理匯率';
  }

  @override
  String convertedPartialWarning(String currencies) {
    return '$currencies 未折算,點擊設定匯率';
  }

  @override
  String get unconvertedBadge => '未折算';

  @override
  String get commonDetail => '詳情';

  @override
  String get conversionDetailTitle => '折算詳情';

  @override
  String get assetConversionToggle => '按主幣種折算';

  @override
  String rateManualApplied(int count) {
    return '已套用 $count 條手動匯率';
  }

  @override
  String get netWorthTrendTitle => '淨值趨勢';

  @override
  String get netWorthTrend3M => '3個月';

  @override
  String get netWorthTrend6M => '6個月';

  @override
  String get netWorthTrend12M => '12個月';

  @override
  String get netWorthTrendAll => '全部';

  @override
  String get netWorthTrendLineNet => '淨資產';

  @override
  String get netWorthTrendLineAssets => '總資產';

  @override
  String get netWorthTrendLineLiabilities => '總負債';

  @override
  String get netWorthFlow => '帳戶淨收支';

  @override
  String get netWorthTransfers => '轉帳淨影響（含費用）';

  @override
  String get netWorthAdjustments => '平帳分類';

  @override
  String get netWorthFxChange => '期間流水匯兌差額';

  @override
  String get netWorthRateFallback => '無當日匯率，採用';

  @override
  String get netWorthFlowBasis => '期初、期末按目前匯率計算。流水優先按交易快照或當日匯率折算，與目前估值之差單列。僅修改餘額會重算期初。';

  @override
  String get netWorthExcludedRate => '缺少匯率，未計入';

  @override
  String get netWorthTrendMultiCurrencyNote => '歷史淨值為各幣種原值相加,未折算';

  @override
  String get txFlagExcludeFromStats => '不計入收支';

  @override
  String get txFlagExcludeFromBudget => '不計入預算';

  @override
  String get txFlagMoreOptions => '更多選項';

  @override
  String get txFlagDialogTitle => '帳單標記';

  @override
  String get txFlagExcludeFromStatsHint => '不計入收支統計,但仍計入帳戶餘額';

  @override
  String get txFlagExcludeFromBudgetHint => '不佔用預算額度';

  @override
  String get txFlagExcludedTag => '不計收支';

  @override
  String get txFlagBudgetExcludedTag => '不計預算';

  @override
  String get txCurrencyLabel => '幣種';

  @override
  String get txRateLabel => '匯率';

  @override
  String get transactionDoubleTapHint => '雙擊再記';

  @override
  String get transactionSavedNextCategory => '已儲存，請選下一筆分類';

  @override
  String txConvertedPreview(Object amount, Object currency) {
    return '≈ $amount $currency';
  }

  @override
  String get txRateMissingHint => '請手動填寫本筆匯率後儲存';

  @override
  String get txCrossCurrencyTransferBlocked => '暫不支援跨幣種轉帳,請分別記兩筆或使用同幣種帳戶';

  @override
  String get ledgerBaseCurrencyLabel => '主幣種';

  @override
  String statsConvertedFootnote(Object currency) {
    return '含外幣,已按各筆記帳時匯率折算為 $currency';
  }

  @override
  String get ledgerCurrencyChangeRecalcHint => '修改本位幣將按當前匯率重算全部歷史交易的折算值';

  @override
  String get recalcForeignTxBanner => '偵測到該帳本有未折算的外幣交易';

  @override
  String get recalcForeignTxAction => '按當前匯率重算折算';

  @override
  String recalcForeignTxDone(int count) {
    return '已重算 $count 筆外幣交易的折算值';
  }

  @override
  String get txCurrencyPickerTitle => '選擇幣種';

  @override
  String recalcSyncCountHint(int count) {
    return '將重算並同步 $count 筆交易';
  }

  @override
  String get exportCsvHeaderCurrency => '幣種';

  @override
  String get importFieldCurrency => '幣種';

  @override
  String get currencyMOP => '澳門元';

  @override
  String get currencyMNT => '蒙古圖格里克';

  @override
  String get currencyKPW => '朝鲜元';

  @override
  String get currencyKHR => '柬埔寨瑞爾';

  @override
  String get currencyLAK => '老撾基普';

  @override
  String get currencyBND => '文萊元';

  @override
  String get currencyNPR => '尼泊爾盧比';

  @override
  String get currencyBTN => '不丹努爾特魯姆';

  @override
  String get currencyMVR => '馬爾地夫拉菲亞';

  @override
  String get currencyAFN => '阿富汗尼';

  @override
  String get currencyUZS => '烏茲別克斯坦索姆';

  @override
  String get currencyTJS => '塔吉克斯坦索莫尼';

  @override
  String get currencyTMT => '土庫曼馬納特';

  @override
  String get currencyKGS => '吉爾吉斯斯坦索姆';

  @override
  String get currencyQAR => '卡塔爾里亞爾';

  @override
  String get currencyKWD => '科威特第納爾';

  @override
  String get currencyBHD => '巴林第納爾';

  @override
  String get currencyOMR => '阿曼里亞爾';

  @override
  String get currencyJOD => '约旦第納爾';

  @override
  String get currencyLBP => '黎巴嫩鎊';

  @override
  String get currencyIQD => '伊拉克第納爾';

  @override
  String get currencyIRR => '伊朗里亞爾';

  @override
  String get currencyYER => '也門里亞爾';

  @override
  String get currencySYP => '敘利亞鎊';

  @override
  String get currencyGEL => '格魯吉亞拉里';

  @override
  String get currencyAMD => '亞美尼亞德拉姆';

  @override
  String get currencyAZN => '亞塞拜然馬納特';

  @override
  String get currencyRON => '羅馬尼亞列伊';

  @override
  String get currencyBGN => '保加利亞列弗';

  @override
  String get currencyRSD => '塞爾維亞第納爾';

  @override
  String get currencyISK => '冰島克朗';

  @override
  String get currencyMDL => '摩爾多瓦列伊';

  @override
  String get currencyALL => '阿爾巴尼亞列克';

  @override
  String get currencyMKD => '北馬其頓第納爾';

  @override
  String get currencyBAM => '波赫可兌換馬克';

  @override
  String get currencyGIP => '直布羅陀鎊';

  @override
  String get currencyGTQ => '瓜地馬拉格查爾';

  @override
  String get currencyHNL => '洪都拉斯伦皮拉';

  @override
  String get currencyNIO => '尼加拉瓜科多巴';

  @override
  String get currencyCRC => '哥斯達黎加科朗';

  @override
  String get currencyPAB => '巴拿馬巴波亞';

  @override
  String get currencyDOP => '多米尼加比索';

  @override
  String get currencyCUP => '古巴比索';

  @override
  String get currencyJMD => '牙買加元';

  @override
  String get currencyTTD => '特立尼達和多巴哥元';

  @override
  String get currencyBSD => '巴哈馬元';

  @override
  String get currencyBBD => '巴巴多斯元';

  @override
  String get currencyBZD => '伯利茲元';

  @override
  String get currencyHTG => '海地古德';

  @override
  String get currencyXCD => '東加勒比元';

  @override
  String get currencyKYD => '開曼群島元';

  @override
  String get currencyAWG => '阿魯巴弗羅林';

  @override
  String get currencyANG => '荷屬安的列斯盾';

  @override
  String get currencyBMD => '百慕大元';

  @override
  String get currencyUYU => '烏拉圭比索';

  @override
  String get currencyPYG => '巴拉圭瓜拉尼';

  @override
  String get currencyBOB => '玻利維亞诺';

  @override
  String get currencyVES => '委內瑞拉玻利瓦爾';

  @override
  String get currencyGYD => '圭亞那元';

  @override
  String get currencySRD => '蘇里南元';

  @override
  String get currencyFJD => '斐濟元';

  @override
  String get currencyPGK => '巴布亞新幾內亞基那';

  @override
  String get currencySBD => '所羅門群島元';

  @override
  String get currencyTOP => '湯加潘加';

  @override
  String get currencyVUV => '瓦努阿圖瓦圖';

  @override
  String get currencyWST => '薩摩亞塔拉';

  @override
  String get currencyXPF => '太平洋法郎';

  @override
  String get currencyKES => '肯尼亞先令';

  @override
  String get currencyGHS => '加納塞地';

  @override
  String get currencyMAD => '摩洛哥迪拉姆';

  @override
  String get currencyDZD => '阿爾及利亞第納爾';

  @override
  String get currencyTND => '突尼斯第納爾';

  @override
  String get currencyLYD => '利比亞第納爾';

  @override
  String get currencyETB => '埃塞俄比亞比爾';

  @override
  String get currencyUGX => '烏干達先令';

  @override
  String get currencyTZS => '坦桑尼亞先令';

  @override
  String get currencyRWF => '盧旺達法郎';

  @override
  String get currencyXAF => '中非法郎';

  @override
  String get currencyXOF => '西非法郎';

  @override
  String get currencyMUR => '毛里求斯盧比';

  @override
  String get currencyBWP => '博茨瓦納普拉';

  @override
  String get currencyNAD => '納米比亞元';

  @override
  String get currencyZMW => '贊比亞克瓦查';

  @override
  String get currencyMWK => '馬拉威乖查';

  @override
  String get currencyMZN => '莫桑比克梅蒂卡爾';

  @override
  String get currencyAOA => '安哥拉宽扎';

  @override
  String get currencyCDF => '剛果法郎';

  @override
  String get currencyGMD => '岡比亞達拉西';

  @override
  String get currencyGNF => '幾內亞法郎';

  @override
  String get currencyLRD => '利比里亞元';

  @override
  String get currencySLE => '塞拉利昂利昂';

  @override
  String get currencySDG => '蘇丹鎊';

  @override
  String get currencySSP => '南蘇丹鎊';

  @override
  String get currencySOS => '索馬利亞先令';

  @override
  String get currencyDJF => '吉布提法郎';

  @override
  String get currencyERN => '厄立特里亞納克法';

  @override
  String get currencyBIF => '布隆迪法郎';

  @override
  String get currencyCVE => '佛得角埃斯庫多';

  @override
  String get currencySTN => '聖多美多布拉';

  @override
  String get currencySCR => '塞舌爾盧比';

  @override
  String get currencyKMF => '科摩羅法郎';

  @override
  String get currencyLSL => '萊索托洛蒂';

  @override
  String get currencySZL => '斯威士蘭里蘭吉尼';

  @override
  String get currencyMGA => '馬達加斯加阿里亞里';

  @override
  String get currencyMRU => '毛里塔尼亞烏吉亞';

  @override
  String get agentAssistantSettingsTitle => 'AI 助理';

  @override
  String get agentAssistantSettingsSubtitle => '管理助理如何使用本機資料和工具。';

  @override
  String get agentAssistantPermissionsEntry => '權限';

  @override
  String get agentAssistantPermissionsEntryDescription => '設定修改資料的工具何時需要你的授權。';

  @override
  String get agentAssistantMemoryEntry => '本機記憶';

  @override
  String get agentAssistantMemoryEntryDescription => '查看和移除僅儲存在本機的記憶。';

  @override
  String get agentAssistantActivityEntry => '最近活動';

  @override
  String get agentAssistantActivityEntryDescription => '查看本機工具呼叫及其結果。';

  @override
  String get agentExecutionDepthEntry => '執行深度';

  @override
  String get agentExecutionDepthEntryDescription => '更高的上限可處理更多步驟，但回應可能較慢。';

  @override
  String agentExecutionDepthSelected(int turns) {
    return '最多 $turns 個模型回合';
  }

  @override
  String get agentExecutionDepthChooseTitle => '執行深度';

  @override
  String get agentExecutionDepthQuick => '快速';

  @override
  String get agentExecutionDepthStandard => '標準';

  @override
  String get agentExecutionDepthDeep => '深入';

  @override
  String get agentExecutionDepthCustom => '自訂';

  @override
  String get agentMemoryTitle => '本機記憶';

  @override
  String get agentMemoryIntro => '這些記憶僅儲存在本機，並且只會用於目前帳本。';

  @override
  String get agentMemoryEmpty => '目前沒有本機記憶。';

  @override
  String get agentMemoryDeleteTitle => '刪除這條記憶？';

  @override
  String get agentMemoryDeleteDescription => '刪除後，AI 助理將不再使用這條記憶。';

  @override
  String get agentMemoryClear => '清空目前帳本記憶';

  @override
  String get agentMemoryClearTitle => '清空目前帳本的全部記憶？';

  @override
  String get agentMemoryClearDescription => '這會移除目前帳本的所有本機記憶，且無法復原。';

  @override
  String get agentActivityTitle => '最近活動';

  @override
  String get agentActivityIntro => '活動紀錄僅儲存在本機，不會參與同步。';

  @override
  String get agentActivityEmpty => '目前沒有助理活動。';

  @override
  String get agentActivityCompleted => '已完成';

  @override
  String get agentActivityFailed => '失敗';

  @override
  String get agentActivityRunning => '進行中';

  @override
  String get agentActivityCancelled => '已取消';

  @override
  String get agentActivityTools => '工具';

  @override
  String get agentActivityToolCompleted => '已完成';

  @override
  String get agentActivityToolDenied => '已拒絕';

  @override
  String get agentActivityToolFailed => '失敗';

  @override
  String get agentRunCancelled => '本次操作已停止。';

  @override
  String get agentRunStop => '停止';

  @override
  String get agentQueryValidationFailed => '查詢參數未能修正，目前無法給出可靠結果。請重試。';

  @override
  String get annualReportInsightsTitle => '年度洞察';

  @override
  String get annualReportInsightsSubtitle => '從資料中發現你的消費習慣';

  @override
  String get annualReportAveragePerRecord => '平均每筆消費';

  @override
  String get annualReportAveragePerRecordDesc => '你每次記帳的平均金額';

  @override
  String get annualReportDailyAverage => '日均支出';

  @override
  String get annualReportDailyAverageDesc => '平均每天花費金額';

  @override
  String get annualReportMonthlyAverage => '月均支出';

  @override
  String get annualReportMonthlyAverageDesc => '平均每月花費金額';

  @override
  String get annualReportBusiestMonth => '最活躍月份';

  @override
  String get annualReportBusiestMonthDesc => '記帳活動最頻繁的月份';

  @override
  String get annualReportCategoryCount => '消費分類數';

  @override
  String get annualReportCategoryCountDesc => '你使用過的消費分類數量';

  @override
  String annualReportCategoryCountValue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count個',
    );
    return '$_temp0';
  }

  @override
  String get annualReportSavingsRate => '儲蓄率';

  @override
  String get annualReportSavingsRatePositive => '今年你存下了收入的這個比例';

  @override
  String get annualReportSavingsRateNegative => '今年支出超過了收入';

  @override
  String get annualReportComparisonTitle => '收支對比';

  @override
  String get annualReportComparisonSubtitle => '每月收入與支出的對比';

  @override
  String get annualReportHighestIncome => '收入最高';

  @override
  String get annualReportHighestExpense => '支出最高';

  @override
  String get annualReportConsistency => '記帳堅持';

  @override
  String annualReportDaysValue(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days天',
    );
    return '$_temp0';
  }

  @override
  String get annualReportSavingsPositive => '恭喜你存下了';

  @override
  String get annualReportSavingsNegative => '今年花超了';

  @override
  String get annualReportMonthlyExpenseTrend => '月度支出趨勢';

  @override
  String get annualReportAchieved => '已達成';

  @override
  String get annualReportNotAchieved => '未達成';

  @override
  String get annualReportDownloadHint => '掃碼下載蜜蜂記帳，開啟你的記帳之旅';

  @override
  String get attachmentKeepOriginal => '附件保留原圖';

  @override
  String get attachmentKeepOriginalDesc => '原圖會占用更多儲存空間和同步流量';

  @override
  String get transactionCopyAction => '複製為新交易';

  @override
  String get transactionCopyUnavailable => '無法複製這筆交易，請檢查帳本和存取權限。';

  @override
  String get aiChatGenericFailure => '抱歉，處理失敗，請重試。';

  @override
  String get aiChatRecordSuccessOne => '✅ 記帳成功';

  @override
  String aiChatRecordSuccessMany(int count) {
    return '✅ 已記帳 $count 筆';
  }

  @override
  String get agentEmptyFinalReply => '已完成。';

  @override
  String creditCardReminderDueSoonTitle(String accountName) {
    return '$accountName繳款日即將到來';
  }

  @override
  String get creditCardReminderDueTodayBody => '今天是繳款日，請確認本期帳單已繳清。';

  @override
  String creditCardReminderDueBody(int paymentDueDay) {
    return '本期繳款日為$paymentDueDay日，請按時繳款。';
  }

  @override
  String get reminderBackupChannelName => '記帳提醒備用';

  @override
  String get reminderBackupChannelDescription => '記帳提醒備用頻道';

  @override
  String get autoBillingChannelName => '螢幕截圖辨識';

  @override
  String get autoBillingChannelDescription => '螢幕截圖自動辨識通知';

  @override
  String get appLinkOpenVoiceBilling => '開啟語音記帳';

  @override
  String get appLinkOpenImageBilling => '開啟圖片記帳';

  @override
  String get appLinkOpenCameraBilling => '開啟拍照記帳';

  @override
  String get appLinkOpenAiAssistant => '開啟 AI 小助理';

  @override
  String get appLinkOpenManualBilling => '開啟手動記帳';

  @override
  String get appLinkNoTargetPage => '未提供目標頁面';

  @override
  String appLinkOpenPage(String page) {
    return '開啟頁面：$page';
  }

  @override
  String appLinkUnknownAction(String action) {
    return '未知的操作：$action';
  }

  @override
  String get appLinkNoLedger => '請先選擇帳本';

  @override
  String get appLinkMissingAmount => '未記帳：請填寫有效金額';

  @override
  String get appLinkMissingCategory => '未記帳：請指定分類';

  @override
  String appLinkCategoryNotFound(String name) {
    return '未記帳：分類「$name」不存在';
  }

  @override
  String get appLinkTypeIncome => '收入';

  @override
  String get appLinkTypeExpense => '支出';

  @override
  String get appLinkTypeTransfer => '轉帳';

  @override
  String appLinkRecorded(String type, String amount) {
    return '已記錄 $type $amount 元';
  }

  @override
  String get appLinkRecordSuccess => '記帳成功';

  @override
  String appLinkParamError(String message) {
    return '參數錯誤：$message';
  }

  @override
  String appLinkRecordFailed(String error) {
    return '記帳失敗：$error';
  }

  @override
  String get appLinkTextDone => '文字處理完成';

  @override
  String appLinkTextFailed(String error) {
    return '文字記帳失敗：$error';
  }

  @override
  String get appLinkNoText => '未提供文字內容';

  @override
  String orphanBudgetTitle(String id) {
    return '預算 #$id';
  }

  @override
  String orphanBudgetNoLedger(String type, String amount, String id) {
    return '$type · ¥$amount · 帳本已刪除（id=$id）';
  }

  @override
  String orphanAttachmentRowTitle(String id) {
    return '附件行 #$id';
  }

  @override
  String orphanAttachmentNoTx(String fileName, String id) {
    return '$fileName · 交易已刪除（txId=$id）';
  }

  @override
  String orphanTagLinkTitle(String id) {
    return '標籤關聯 #$id';
  }

  @override
  String orphanTagLinkNoTx(String txId, String tagId) {
    return '交易已刪除（txId=$txId, tagId=$tagId）';
  }

  @override
  String orphanTagLinkNoTag(String txId, String tagId) {
    return '標籤已刪除（txId=$txId, tagId=$tagId）';
  }

  @override
  String orphanTxTitle(String id) {
    return '交易 #$id';
  }

  @override
  String orphanTxNoMissing(String type, String amount, String missing) {
    return '$type · ¥$amount · $missing 已刪除';
  }

  @override
  String orphanTxNoCategory(String type, String amount, String id) {
    return '$type · ¥$amount · 分類已刪除（categoryId=$id）';
  }

  @override
  String orphanSubcategoryTitle(String name, String id) {
    return '子分類「$name」#$id';
  }

  @override
  String orphanSubcategoryNoParent(String kind, String id) {
    return '$kind · 父分類已刪除（parentId=$id）';
  }

  @override
  String orphanBudgetNoCategory(String type, String amount, String id) {
    return '$type · ¥$amount · 分類已刪除（categoryId=$id）';
  }

  @override
  String orphanSharedSubcategoryTitle(String name) {
    return '共享子分類「$name」';
  }

  @override
  String orphanSharedSubcategoryNoParent(String id) {
    return '父分類已刪除（parentSyncId=$id）';
  }

  @override
  String get orphanSharedTagOverrideTitle => '共享標籤覆寫';

  @override
  String orphanSharedTagNoTx(String txId, String tagId) {
    return '交易已刪除（txSyncId=$txId, tagSyncId=$tagId）';
  }

  @override
  String get orphanFileNoRef => '附件檔案無資料庫引用';

  @override
  String get orphanCustomIconNoRef => '分類自訂圖示無資料庫引用';

  @override
  String get orphanSharedIconNoRef => '共享分類圖示快取無資料庫引用';

  @override
  String orphanSyncChangeTitle(String id) {
    return '同步變更 #$id';
  }

  @override
  String orphanSyncChangeNoEntity(String entityType, String action, String id) {
    return '$entityType · $action · 實體已刪除（syncId=$id）';
  }

  @override
  String get customIconFileMissing => '圖片檔案不存在';

  @override
  String get customIconFileTooLarge => '圖片檔案過大，最大支援 5MB';

  @override
  String get customIconUnsupportedFormat => '不支援的圖片格式';

  @override
  String get customIconCompressFailed => '圖片壓縮失敗';

  @override
  String customIconSaveFailed(String error) {
    return '儲存圖示失敗：$error';
  }

  @override
  String get sharePosterAppText => 'BeeCount - 蜜蜂記帳';

  @override
  String get sharePosterDefaultLedgerName => '預設帳本';

  @override
  String get aiProviderNotConfiguredText => '未設定文字對話服務商';

  @override
  String aiProviderMissingTextModelFor(String name) {
    return '服務商 $name 未設定文字模型';
  }

  @override
  String get aiProviderNotConfiguredTextUsable => '未設定可用的文字對話服務商';

  @override
  String get aiProviderNotConfiguredVision => '未設定圖像理解服務商';

  @override
  String get aiProviderNotConfiguredSpeech => '未設定語音轉文字服務商';

  @override
  String get aiProviderNoVisionModel => '未設定視覺模型';

  @override
  String get aiProviderNoSpeechModel => '未設定語音模型';

  @override
  String get aiProviderEmptyResponse => 'API 回傳空回應';

  @override
  String get xlsxEmptyFile => 'Excel 檔案為空或無法讀取';

  @override
  String get xlsxEmptySheet => '工作表為空';

  @override
  String xlsxParseFailed(String error) {
    return '解析 Excel 檔案失敗：$error';
  }

  @override
  String rateFetchAllSourcesFailed(String errors) {
    return '全部來源失敗：$errors';
  }

  @override
  String rateFetchSourcePayloadInvalid(String source) {
    return '匯率來源 $source 回傳格式異常';
  }

  @override
  String donationPurchaseFailedWith(String error) {
    return '購買失敗：$error';
  }

  @override
  String get donationPurchaseRequestFailed => '購買請求失敗';

  @override
  String get donationUnknownError => '未知錯誤';

  @override
  String get donationVerificationFailed => '購買驗證失敗';

  @override
  String donationRestoreFailed(String error) {
    return '恢復購買失敗：$error';
  }

  @override
  String get updateDownloadDone => '完成';

  @override
  String get attachmentArchiveMissing => '附件歸檔檔案不存在';

  @override
  String get attachmentArchiveInvalidFormat => '附件歸檔格式錯誤：缺少 metadata.json';

  @override
  String get categoryPackageCompressFailed => '壓縮失敗';

  @override
  String get categoryPackageFileMissing => '檔案不存在';

  @override
  String get categoryPackageMissingYaml => '無效的分類包：缺少 categories.yaml';

  @override
  String get categoryPackageInvalidFormat => '無效的設定檔格式';

  @override
  String get configExportInvalidYaml => '無效的 YAML 格式';

  @override
  String get configExportTransferCategoryMissing => '轉帳分類不存在';

  @override
  String configExportFileMissing(String path) {
    return '檔案不存在：$path';
  }

  @override
  String ledgerTargetIdExists(String id) {
    return '目標帳本 ID 已存在：$id';
  }

  @override
  String get ledgerMissing => '帳本不存在';

  @override
  String get sharedLedgerBalanceRestricted => '共享帳本成員無法修改帳戶餘額';

  @override
  String get accountMissing => '帳戶不存在';

  @override
  String get syncCloudUnavailable => '雲端服務無法使用，請檢查設定或登入狀態';

  @override
  String syncHealthLedgerMissing(String id) {
    return '本機找不到 ledger=$id';
  }

  @override
  String get logExportTitle => '=== BeeCount 日誌匯出 ===';

  @override
  String logExportTime(String time) {
    return '匯出時間：$time';
  }

  @override
  String logExportCount(int count) {
    return '日誌數量：$count';
  }

  @override
  String get creditCardOverpayment => '溢繳款';

  @override
  String get creditCardDebtHint => '填寫目前總欠款，輸入正數；沒有欠款填 0。';

  @override
  String get creditCardOverpaymentHint => '填寫多還後留在信用卡裡的金額，輸入正數。';

  @override
  String get creditCardAmountInvalid => '請輸入有效金額；信用卡欠款或溢繳款請填寫非負數。';

  @override
  String get creditCardReminderDueRequired => '開啟提醒前，請填寫繳款日。';

  @override
  String get creditCardEstimateHint => '按已記流水估算，實際可用金額以銀行為準。';

  @override
  String get accountAllFlows => '全部流水';

  @override
  String get accountOutflows => '支出與轉出';

  @override
  String get accountInflows => '收入與轉入';

  @override
  String get positiveAssetBalance => '正餘額資產';

  @override
  String get negativeAssetBalanceHint => '帳戶負餘額已從總資產扣減。';

  @override
  String get importAccountCurrencyPreview => '確認帳戶幣種';

  @override
  String get importAccountCurrencyPreviewHint => '按幣種建立或複用帳戶，同名多幣種會拆分，舊帳戶不變。缺失幣種時依序參考已有帳戶、可確定的帳戶幣種與帳本幣種。當天明細相同的帳單逐筆比對，優先跳過時間最接近的一筆。';

  @override
  String get importCurrencyInvalid => '幣種無效，請修正對應行：';

  @override
  String get transactionReceiptAction => '產生小票';

  @override
  String get transactionReceiptTitle => '記帳小票';

  @override
  String get transactionReceiptFields => '選擇小票中展示的資訊';

  @override
  String get transactionReceiptLedger => '帳本';

  @override
  String get transactionReceiptTags => '標籤';

  @override
  String get transactionReceiptFooter => '認真記錄，好好生活';

  @override
  String get transactionReceiptUnavailable => '無法產生小票，請檢查這筆交易是否仍然存在。';

  @override
  String get transactionReceiptShareFailed => '分享失敗，請重試。';

  @override
  String get v4RecordingMoreCategories => '更多分類';

  @override
  String get v4RecordingCategoryColumns => '快捷分類每行數量';

  @override
  String get v4RecordingCategoryColumnsFour => '4 個（預設）';

  @override
  String get v4RecordingCategoryColumnsFive => '5 個';

  @override
  String get v4RecordingCategoryColumnsScope => '在此裝置的收支記帳頁生效';

  @override
  String get v4RecordingCategorySort => '分類排序';

  @override
  String get v4RecordingCategorySortCustom => '自訂';

  @override
  String get v4RecordingCategorySortCount => '按筆數';

  @override
  String get v4RecordingCategorySortRecent => '最近使用';

  @override
  String get v4RecordingCategorySortHint => '最近使用按目前帳本的帳單日期排序';

  @override
  String get v4RecordingCalculationHint => '支援 + − × ÷ 四則運算';

  @override
  String v4RecordingActualAmount(String amount) {
    return '實際入帳：$amount';
  }

  @override
  String get v4RecordingSaveNext => '再記一筆';

  @override
  String get v4RecordingClearAmount => '清空金額';

  @override
  String get v4RecordingSelectCategory => '請選擇分類';

  @override
  String get v4RecordingSaveFailed => '儲存失敗，請重試';

  @override
  String get v4RecordingCategoriesFailed => '分類載入失敗';

  @override
  String get v4RecordingRetry => '重試';

  @override
  String get v4RecordingDiscardTitle => '放棄本次記帳？';

  @override
  String get v4RecordingDiscardMessage => '尚未儲存的金額、備註和選擇將被清除。';

  @override
  String get v4RateInvalid => '請輸入大於 0 的有效匯率';

  @override
  String v4RecordingConvertedLabel(String currency) {
    return '折合 $currency';
  }

  @override
  String get v4CategoryToolsTitle => '分類工具';

  @override
  String get v4CategoryToolsHint => '排序、匯入、分享與預設分類';

  @override
  String get v4AttachmentPending => '待儲存';

  @override
  String get v4ClearSelection => '清空選擇';

  @override
  String get v4HomeAllTransactions => '全部明細';

  @override
  String get v4HomeBatch => '批次';

  @override
  String get v4HomeMonthExpense => '本月支出';

  @override
  String get v4HomeMonthIncome => '本月收入';

  @override
  String get v4HomeMonthBalance => '本月結餘';

  @override
  String get v4AmountsShow => '顯示金額';

  @override
  String get v4AmountsHide => '隱藏金額';

  @override
  String get v4SearchTitle => '帳單搜尋';

  @override
  String get v4SearchRecent => '最近搜尋';

  @override
  String get v4SearchClearHistory => '清除搜尋紀錄';

  @override
  String get v4SearchInvert => '反選';

  @override
  String get v4SearchScope => '調整範圍';

  @override
  String get v4SearchOriginalAmount => '原幣金額';

  @override
  String get v4SearchLedgerAmount => '折算金額';

  @override
  String get v4SearchInvalidRange => '請填寫有效的非負金額，並確認起止範圍正確';

  @override
  String get v4SearchSetTags => '設定標籤';

  @override
  String get v4SearchTagsSaved => '所選帳單的標籤已更新';

  @override
  String get v4SearchAll => '全部';

  @override
  String get v4SearchHint => '搜尋備註、分類、金額、標籤';

  @override
  String get v4SearchFilterActive => '已套用篩選';

  @override
  String v4SearchSelected(int count) {
    return '已選擇 $count 筆';
  }

  @override
  String get v4DetailMonth => '本月';

  @override
  String get v4DetailYear => '本年';

  @override
  String get v4DetailCumulative => '累計';

  @override
  String get v4DetailCustom => '指定週期';

  @override
  String get v4DetailTrend => '累計金額趨勢';

  @override
  String get v4DetailShare => '佔比';

  @override
  String get v4DetailMissingCategory => '分類已不存在';

  @override
  String get v4DetailRecent => '近期帳單';

  @override
  String get v4DetailCollapse => '收起明細';

  @override
  String v4DetailCategoryChildren(int count) {
    return '一級分類 · $count 個二級分類';
  }

  @override
  String v4DetailAmountLabel(String period, String kind) {
    return '$period$kind';
  }

  @override
  String v4DetailAllTransactions(int count) {
    return '檢視全部 $count 筆';
  }

  @override
  String v4DetailRecord(String name) {
    return '記一筆 · $name';
  }

  @override
  String get minePreferences => '偏好設定';

  @override
  String get mineRecordingSettings => '記帳設定';

  @override
  String get mineRecordingSettingsDesc => '工具列、鍵盤與記帳習慣';

  @override
  String get mineJournalSettings => '帳單顯示與手勢';

  @override
  String get mineJournalSettingsDesc => '金額、備註、時間與滑動操作';

  @override
  String get mineCurrencySettings => '幣別與匯率';

  @override
  String get mineGeneralSettings => '一般與安全';

  @override
  String get mineGeneralSettingsDesc => '語言、桌面小工具與應用程式鎖';

  @override
  String get v4MineCloudGroup => '資料與同步';

  @override
  String get v4MineFeaturesGroup => '記帳工具';

  @override
  String get v4MineHelpGroup => '應用程式資訊';

  @override
  String get v4MineSupportGroup => '報告與分享';

  @override
  String get v4ConfigImportWarning => '匯入將覆蓋現有設定，建議先備份目前設定。';

  @override
  String get v4CategoryPresetIcons => '預設圖示';

  @override
  String get v4CategoryCommonIcons => '常用';

  @override
  String get v4CategoryImageHint => '保留圖片原色與透明背景，選擇後裁切為正方形。';

  @override
  String get welcomePreferencesLater => '這些偏好之後都可以修改。';

  @override
  String get welcomeRestoreTitle => '歡迎回來。';

  @override
  String get welcomeRestoreDescription => '恢復熟悉的帳本，接著記錄你的日常。';

  @override
  String get welcomeReadyDescription => '放心記下日常，資料始終由你掌控。';

  @override
  String get welcomeCloudLater => '無需現在設定。進入後可在「我的 · 雲端服務」中開啟。';

  @override
  String get welcomeSelectBackup => '選擇備份檔案';

  @override
  String get welcomeRestoreContinue => '匯入設定並繼續';

  @override
  String get welcomeRestoreLedgersAccounts => '帳本與帳戶';

  @override
  String get welcomeRestoreCategoriesTags => '分類與標籤';

  @override
  String get welcomeRestoreSettings => '應用設定與偏好';

  @override
  String get welcomeAttachmentRestoreTitle => '把回憶也帶回來。';

  @override
  String get welcomeAttachmentRestoreDescription => '先還原附件檔案。匯入帳單 CSV 或進行雲端同步後，附件會連結到對應帳單。';

  @override
  String get welcomeAttachmentBackupDescription => 'TAR.GZ · 票據、截圖等附件';

  @override
  String get welcomeImportAttachmentsContinue => '匯入附件並完成';

  @override
  String get v4QuickAddSlideHint => '長按後滑向目標，放開進入';

  @override
  String get v4AccountDetailTitle => '帳戶詳情';

  @override
  String get v4AmountInvalid => '請輸入有效金額';

  @override
  String get v4TagCategories => '關聯分類';

  @override
  String get v4TagRecord => '使用此標籤記一筆';

  @override
  String get v4TagDistribution => '分類分佈';

  @override
  String get v4TagOriginalLedgerTotals => '按原帳本金額彙總';

  @override
  String get v4TagToolsTitle => '標籤工具';

  @override
  String get v4TagToolsHint => '新增、匯入、預設產生與清理';

  @override
  String get v4TrendClosing => '期末金額';

  @override
  String get v4TrendOpening => '期初金額';

  @override
  String get v4TrendChange => '期間變化';

  @override
  String get v4TrendChangeRate => '變化比例';

  @override
  String get v4DataBills => '帳單資料';

  @override
  String get v4DataCategories => '分類與標籤';

  @override
  String get v4DataConfiguration => '應用設定與空間';

  @override
  String get v4DataAttachments => '帳單附件';

  @override
  String get v4CustomIcons => '自訂圖示';

  @override
  String get v4AnalyticsTrend => '收支趨勢';

  @override
  String get v4AnalyticsShowRanking => '顯示分類排行';

  @override
  String get v4AnalyticsShowPie => '顯示分類環圖';

  @override
  String get v4AnalyticsView => '統計視角';

  @override
  String get v4AnalyticsRecalculate => '補折算';

  @override
  String get aiProviderShowKey => '顯示密鑰';

  @override
  String get aiProviderHideKey => '隱藏密鑰';

  @override
  String get aiPromptShare => '分享提示詞';

  @override
  String get aiPromptPaste => '貼上提示詞';

  @override
  String get v4AIChatSend => '傳送訊息';

  @override
  String get v4RecurringLastGeneratedLabel => '最近產生';

  @override
  String get v4TransactionDetailTitle => '帳單詳情';

  @override
  String get v4TransactionDetailSnapshot => '歷史折算';

  @override
  String get v4TransactionDetailSnapshotRate => '記帳時匯率';

  @override
  String v4DetailConvertedScope(String currency) {
    return '已按目前帳本幣種 $currency 彙總';
  }

  @override
  String v4DetailMissingConversion(int count, String currencies) {
    return '$count 筆未折算 · $currencies，暫不顯示彙總金額';
  }

  @override
  String v4DetailRateDate(String date) {
    return '匯率日期 $date';
  }

  @override
  String v4DetailRatesStale(String date) {
    return '匯率已超過 7 天 · $date';
  }

  @override
  String get v4ShareCardTitle => '分享卡片';

  @override
  String get v4ShareCardProfile => '我的檔案';

  @override
  String get v4InsightsCategoryShare => '分類佔比';

  @override
  String get v4InsightsShareHint => '點選分類，檢視它在總額中的佔比';

  @override
  String get v4InsightsTapBar => '點柱形，檢視對應收支';

  @override
  String get v4InsightsAverageTitle => '平均值怎麼算';

  @override
  String get v4InsightsAverageDays => '按本週期截至今天已發生的天數計算，沒有記帳的日期也計入；不包含未來日期。';

  @override
  String get v4InsightsAverageMonths => '按本年度截至今天已發生的月份計算，沒有記帳的月份也計入；不包含未來月份。';

  @override
  String get v4InsightsAverageYears => '按帳本記錄跨越的年份計算，沒有記帳的年份也計入；不包含未來年份。';

  @override
  String get v4InsightsDaysUnit => '天';

  @override
  String get v4InsightsMonthsUnit => '個月';

  @override
  String get v4InsightsYearsUnit => '年';

  @override
  String get v4InsightsBalanceComposition => '收支構成';

  @override
  String get v4InsightsBalanceEquation => '結餘 = 收入 − 支出';

  @override
  String get v4InsightsPreviousPeriod => '上一期';

  @override
  String get v4InsightsNextPeriod => '下一期';

  @override
  String get v4InsightsOtherCategories => '其他分類';

  @override
  String get v4InsightsSortedByAmount => '按金額排序';

  @override
  String get v4InsightsNoData => '換個統計週期，或點上方 Tab 切換收支視角。';

  @override
  String v4InsightsTrendTitle(String type) {
    return '$type趨勢';
  }

  @override
  String v4InsightsAmountUnit(String currency) {
    return '單位：$currency';
  }

  @override
  String get v4InsightsCollapseCategories => '收起分類';

  @override
  String v4InsightsAllCategories(int count) {
    return '全部 $count 個分類';
  }

  @override
  String get v4AssetsAllAccounts => '全部帳戶';

  @override
  String get v4AssetsByCurrency => '按幣種檢視';

  @override
  String get v4AssetsUnifiedConversion => '統一折算';

  @override
  String get v4AssetsCurrencyView => '金額顯示方式';

  @override
  String get v4AssetsHiddenIncluded => '隱藏帳戶仍計入淨資產';

  @override
  String v4AssetsIncludesHidden(int count) {
    return '含 $count 個隱藏帳戶';
  }

  @override
  String get v4AssetsOrder => '資產排序';

  @override
  String get v4AssetsOrderHint => '拖曳右側把手調整分組或組內帳戶的順序。';

  @override
  String get v4AssetsSeparateCurrencyHint => '分別檢視各幣種，不混合相加。';

  @override
  String get v4AssetsOriginal => '原幣';

  @override
  String get v4AssetsDefaultExpense => '預設支出';

  @override
  String get v4AssetsDefaultIncome => '預設收入';

  @override
  String get v4AssetsTrend => '趨勢';

  @override
  String get v4AssetsComposition => '構成';

  @override
  String get v4TransactionRowFieldsTitle => '完整帳單欄位';

  @override
  String v4TransactionRowMoreFields(int count) {
    return '更多$count項';
  }

  @override
  String get v4TransactionRowReadOnly => '唯讀';

  @override
  String get v4TransactionRowAccess => '存取狀態';

  @override
  String get v4SharePosterProfileEyebrow => '這是我的記帳日常';

  @override
  String get v4SharePosterDayCaption => '天，把生活認真記下。';

  @override
  String get v4SharePosterProfileJourney => '把記錄，變成一個小習慣。';

  @override
  String get v4SharePosterOpenSourceBody => '資料由你掌握，程式碼向你開放。\n和社群一起，讓記帳保持簡單。';

  @override
  String get v4SharePosterOpenSourceAction => '了解開源';

  @override
  String get v4SharePosterTopIncome => 'TOP 3 收入';

  @override
  String get v4SharePosterAverageRecords => '日均記帳';

  @override
  String get v4ResourceParent => '上級';

  @override
  String get v4AccountNetWorthLabel => '計入淨資產';

  @override
  String get v4AccountIncluded => '已計入';

  @override
  String get v4AccountLinkedBooks => '關聯帳本';

  @override
  String get v4AccountCashflow => '帳戶收支';

  @override
  String get v4AccountNetIncome => '收支差額';

  @override
  String get v4AccountStatsExcludeTransfers => '轉帳不計入收支';

  @override
  String get v4AccountBalanceRangeNote => '目前餘額不隨時間範圍改變。';

  @override
  String get v4AccountNoTrend => '目前範圍暫無歷史記錄';

  @override
  String get v4AccountNoPeer => '請先新增另一個同幣種帳戶，再進行轉帳。';

  @override
  String get v4AccountActions => '帳戶操作';

  @override
  String get v4DetailAllTime => '全部時間';

  @override
  String v4AccountLedgerCount(int count) {
    return '$count 個帳本';
  }

  @override
  String get appearanceCardMaterial => '面板卡片材質';

  @override
  String get appearanceCardMaterialDescription => '調整面板上卡片的透明度和磨砂。列表行共用外層卡片，底部導覽保持清晰。';

  @override
  String get appearanceCardTransparency => '卡片透明度';

  @override
  String get appearanceCardOpaque => '不透明';

  @override
  String get appearanceCardTransparent => '更透明';

  @override
  String get appearanceCardBlur => '磨砂強度';

  @override
  String get appearanceCardBlurOff => '關閉';

  @override
  String get appearanceCardBlurStrong => '更強';

  @override
  String get appearanceCardMaterialReset => '恢復預設材質';

  @override
  String get appearanceCardMaterialPreview => '即時預覽';

  @override
  String get appearanceCardMaterialPreviewBody => '卡片文字與圖示保持清晰';

  @override
  String appearanceCardMaterialSummary(int transparency, int blur) {
    return '透明度 $transparency% · 磨砂 $blur';
  }

  @override
  String get aboutBrandStatement => '記下生活，也把資料留給自己。';

  @override
  String get aboutHelpSupport => '幫助與支援';

  @override
  String get aboutProductDetails => '了解這款產品';

  @override
  String get v4HomeBudgetAvailable => '預算可用';

  @override
  String get v4HomeUseCompactSummary => '切換為精簡彙總';

  @override
  String get v4HomeUseStandardSummary => '切換為完整彙總';

  @override
  String get v4HomeSummaryStyle => '首頁彙總樣式';

  @override
  String get ledgerSetDefault => '設為預設帳本';

  @override
  String get ledgerClearDefault => '取消預設帳本';

  @override
  String get ledgerSetDefaultHint => '下次啟動時優先開啟此帳本';

  @override
  String get ledgerClearDefaultHint => '下次啟動時開啟上次使用的帳本';

  @override
  String get ledgerIconTitle => '帳本圖示';

  @override
  String get homeDefaultBrandIcon => '顯示首頁預設圖示';

  @override
  String get ledgerAppearanceTitle => '帳本外觀';

  @override
  String get ledgerClearHint => '刪除全部帳單，保留帳本';

  @override
  String get ledgerRemoveDeviceHint => '保留雲端副本，未同步的變更會遺失';

  @override
  String get ledgerDeleteHint => '刪除帳本及其全部帳單';

  @override
  String get ledgerDeleteCloudHint => '同時刪除本機和雲端的帳本及帳單';

  @override
  String get ledgerCoverTitle => '帳本背景圖';

  @override
  String get homeSwipeMonth => '上滑到下個月，下滑到上個月';

  @override
  String get homePullSearch => '下拉搜尋';

  @override
  String get homeReleaseSearch => '放開搜尋';

  @override
  String get homeJournalTools => '首頁操作';

  @override
  String get ledgerCoverHint => '圖片僅儲存在本機，只用於此帳本的首頁彙總卡。';

  @override
  String get ledgerCoverPick => '從相簿選擇';

  @override
  String get ledgerCoverReset => '恢復預設';

  @override
  String get ledgerCoverReadError => '無法讀取這張圖片，請換一張試試。';

  @override
  String get ledgerCoverSaveError => '未能儲存背景圖，請稍後再試。';

  @override
  String get v4HomeSummaryFull => '完整';

  @override
  String get v4HomeSummaryCompact => '精簡';

  @override
  String get v4HomeSummarySliding => '滑動';

  @override
  String v4HomeSummaryStyleOption(String style) {
    return '$style彙總';
  }

  @override
  String get v4HomeSummaryFullDescription => '突出支出，顯示收入、結餘和預算';

  @override
  String get v4HomeSummaryCompactDescription => '預算環與支出、收入、結餘同頁顯示';

  @override
  String get v4HomeSummarySlidingDescription => '固定預算環，橫滑檢視收支與結餘';

  @override
  String get v4HomeBudgetExceeded => '超支';

  @override
  String get recordingProgressSaving => '正在記帳';

  @override
  String get recordingProgressRecognizing => '正在辨識帳單';

  @override
  String get recordingProgressRecognizingDetail => '整理金額、分類與備註';

  @override
  String get recordingProgressSavingDetail => '正在儲存本次辨識的記錄';

  @override
  String get recordingProgressSlow => '這次處理時間稍長，仍在繼續處理。';

  @override
  String get v4RecurringNotGeneratedYet => '尚未產生';

  @override
  String v4RecurringNextToday(String date) {
    return '下次 $date · 今天';
  }

  @override
  String v4RecurringNextTomorrow(String date) {
    return '下次 $date · 明天';
  }

  @override
  String v4RecurringNextInDays(String date, int days) {
    return '下次 $date · $days天後';
  }

  @override
  String get v4RecurringStatusPaused => '已暫停';

  @override
  String get v4RecurringStatusCompleted => '已完結';

  @override
  String get v4RecurringStatusBlocked => '等待帳戶恢復';

  @override
  String v4RecurringAccountHiddenWarning(String account) {
    return '關聯帳戶「$account」已隱藏，暫停自動記帳';
  }

  @override
  String v4RecurringToAccountHiddenWarning(String account) {
    return '轉入帳戶「$account」已隱藏，暫停自動記帳';
  }

  @override
  String get v4RecurringAccountMissingWarning => '關聯帳戶不存在，請重新選擇帳戶';

  @override
  String v4RecurringMonthlyOnDay(String freq, int day) {
    return '$freq $day 日';
  }

  @override
  String v4RecurringWithAnchor(String freq, String anchor) {
    return '$freq · $anchor';
  }

  @override
  String get v4RecurringPreviewTitle => '接下來的記帳日期';

  @override
  String v4RecurringPreviewCount(int count) {
    return '接下來 $count 次';
  }

  @override
  String get v4RecurringPreviewEmptyEnded => '已超過結束日期，後續不再產生新的記帳排程。';

  @override
  String get v4RecurringPreviewPausedHint => '規則已暫停，開啟後恢復排程。';

  @override
  String get v4RecurringPreviewDueToday => '今天 · 儲存後立即產生';

  @override
  String get v4RecurringPreviewPendingCatchUp => '待補記 · 儲存後立即產生';

  @override
  String get v4RecurringPreviewTomorrow => '明天';

  @override
  String v4RecurringPreviewInDays(int days) {
    return '$days天後';
  }

  @override
  String v4RecurringPreviewMonthEndTag(String when) {
    return '$when · 月末對齊';
  }

  @override
  String v4RecurringPreviewPreservedNote(String date) {
    return '已保留上次進度（$date），修改金額或備註不會重複產生當期帳單。';
  }

  @override
  String v4RecurringPreviewMonthEndNote(int day) {
    return '月末對齊：遇到天數不足的月份，自動在該月最後一天記帳，次月恢復 $day 日。';
  }

  @override
  String get v4RecurringAccountHiddenBadge => '（已隱藏）';

  @override
  String get v4RecurringAmountExpense => '每次支出';

  @override
  String get v4RecurringAmountIncome => '每次收入';

  @override
  String get v4RecurringAmountTransfer => '每次轉帳';

  @override
  String get v4RecurringAutomatic => '自動記帳';

  @override
  String v4RecurringNextCaption(String when) {
    return '下次記帳 · $when';
  }

  @override
  String get v4RecurringUsageSummary => '開啟或返回 App 時檢查到期帳單。點選卡片可設定執行方式和提醒。';

  @override
  String get fullDataExportTitle => '匯出全部資料';

  @override
  String get fullDataExportSubtitle => '所有帳本、圖片附件和設定 · ZIP';

  @override
  String get fullDataExportDescription => '將此裝置上的所有帳本打包成一個 ZIP。解壓後可按帳本名稱瀏覽帳單 CSV 和圖片附件。';

  @override
  String get fullDataExportLedgers => '所有帳本與帳單';

  @override
  String get fullDataExportAttachments => '圖片附件';

  @override
  String get fullDataExportConfiguration => '帳戶、分類、標籤與其他設定';

  @override
  String get fullDataExportPrivacy => 'ZIP 包含個人記帳資料，請妥善保管。';

  @override
  String get fullDataExportGenerate => '產生 ZIP';

  @override
  String get fullDataExportGenerating => '正在產生 ZIP…';

  @override
  String fullDataExportReady(int ledgers, int attachments) {
    return 'ZIP 已產生 · $ledgers 個帳本 · $attachments 個圖片檔案';
  }

  @override
  String fullDataExportMissing(int count) {
    return '$count 項檔案未能加入。缺失項見 missing_files.csv。';
  }

  @override
  String get fullDataExportShare => '儲存或分享 ZIP';

  @override
  String get fullDataExportAgain => '重新產生';

  @override
  String get fullDataExportError => '產生 ZIP 失敗。請檢查可用儲存空間後重試。';

  @override
  String get fullDataExportShareError => '無法開啟系統分享，請重試。';

  @override
  String get transactionMoveAction => '移至帳本';

  @override
  String get transactionMoveChooseLedger => '選擇目標帳本';

  @override
  String get transactionMoveNoTarget => '需要另一本本位幣相同的個人帳本。';

  @override
  String get transactionMoveConfirmTitle => '確認移動';

  @override
  String transactionMoveConfirmMessage(int count, String source, String target) {
    return '將 $count 筆帳單從「$source」移至「$target」。';
  }

  @override
  String get transactionMoveCommit => '移動';

  @override
  String get transactionMoveWorking => '正在移動帳單';

  @override
  String transactionMoveDone(int count) {
    return '已移動 $count 筆帳單';
  }

  @override
  String get transactionMoveChanged => '帳本或所選帳單已變更，請重新整理後再選擇。';

  @override
  String get transactionMoveUnsynced => '請先同步兩本帳本及附件，再移動帳單。';

  @override
  String get transactionMovePending => '等待雲端確認。重新連線後會繼續恢復。';

  @override
  String get transactionMoveFailed => '無法移動帳單，請確認連線後再試一次。';

  @override
  String get cloudRecurringOwner => '由 Cloud 按規則處理';

  @override
  String get cloudRecurringPausedService => 'Cloud 自動記帳已停用，請檢查伺服器設定。';

  @override
  String get cloudRecurringPending => '本機週期帳單';

  @override
  String get cloudRecurringWaiting => '等待同步';

  @override
  String get cloudRecurringReview => '核對';

  @override
  String get cloudRecurringSimilar => 'Cloud 有相似帳單，請選擇關聯或分別保留。';

  @override
  String get cloudRecurringInvalid => '請核對關聯的分類、帳戶和記帳日期。';

  @override
  String get cloudRecurringAdopt => '交給 Cloud';

  @override
  String get cloudRecurringCreateSeparate => '建立獨立的雲端規則';

  @override
  String get cloudRecurringLink => '選擇同一筆既有規則，或建立獨立的雲端規則。';

  @override
  String get cloudRecurringConflict => '規則已在其他裝置更新或正在入帳，請核對最新版本。';

  @override
  String get cloudRecurringUpgrade => '目前 Cloud 無法讀取此帳本的週期規則。請確認帳本已同步，並將伺服器升級至支援週期規則的版本。';

  @override
  String get cloudRecurringCached => '離線 · 顯示上次同步的規則，Cloud 仍依已確認規則執行。';

  @override
  String get cloudRecurringDraft => '本機草稿，待提交';

  @override
  String get cloudRecurringSaveDraft => '儲存草稿';

  @override
  String get cloudRecurringName => '規則名稱';

  @override
  String get cloudRecurringZone => '規則時區';

  @override
  String get cloudRecurringConfirm => '確認這些記帳日期後儲存至 Cloud。';

  @override
  String get cloudRecurringDistinct => '確認這是另一筆獨立的週期帳單';

  @override
  String get cloudRecurringConflictDraft => '採用最新規則後重新編輯';

  @override
  String get cloudRecurringManualReview => '這筆本機流水有修改或附件，請先在明細中核對兩筆記錄，再處理重複項目。';

  @override
  String get cloudRecurringDeletedHistory => '部分期次的雲端流水已刪除。確認後將移除這些流水的本機副本。';

  @override
  String get cloudRecurringKeepCloud => '以下期次已有流水。確認後保留已入帳的一筆，移除本機尚未上傳的重複副本。';

  @override
  String get cloudRecurringDraftChanges => '草稿中修改的欄位';

  @override
  String get cloudRecurringWeekDay => '每週星期幾';

  @override
  String get cloudRecurringYearMonth => '每年第幾月';

  @override
  String get cloudRecurringSyncFirst => '請先完成帳本同步再交接。';

  @override
  String get aiChatNavigation => '對話操作';

  @override
  String get aiChatNew => '新對話';

  @override
  String get aiChatHistory => '歷史對話';

  @override
  String get aiChatNoHistory => '這個帳本還沒有歷史對話。';

  @override
  String get aiChatPermissionsDepth => '權限與執行深度';

  @override
  String get aiChatClearCurrent => '清空這段對話';

  @override
  String get aiChatAnswerActions => '回答操作';

  @override
  String get aiChatCopyAnswer => '複製回答';

  @override
  String get aiChatAskAgain => '再問一次';

  @override
  String get aiChatRepeatQuery => '按相同條件重新查詢';

  @override
  String aiChatCheckedCount(int count) {
    return '已查帳 $count 項';
  }

  @override
  String get aiChatQueryProcess => '執行過程';

  @override
  String get aiChatWriteAccess => '記帳授權';

  @override
  String get aiChatWriteQuestion => '將這筆寫入帳本？';

  @override
  String get aiChatConfirmWrite => '確認記帳';

  @override
  String get aiChatWriteCancelled => '已取消，這筆沒有記入帳本。';

  @override
  String get aiChatInterrupted => '回答中斷';

  @override
  String get aiChatStopped => '已停止回答';

  @override
  String get aiChatHiddenMessage => '隱私模式已隱藏訊息內容';

  @override
  String get aiChatReceiptView => '查看這筆帳單';

  @override
  String get aiChatReplyDetails => '展開完整回答';

  @override
  String get agentAnswerIncomeExpense => '收支結餘';

  @override
  String agentAnswerMonthBalance(String month) {
    return '$month結餘';
  }

  @override
  String get agentAnswerAccountBreakdown => '分帳戶支出';

  @override
  String get agentAnswerLowerExpense => '比上期少支出';

  @override
  String get agentAnswerHigherExpense => '比上期多支出';

  @override
  String get agentAnswerEqualExpense => '與上期支出持平';

  @override
  String get agentAnswerUnassignedAccount => '未指定帳戶';

  @override
  String agentAnswerTransferNote(int count) {
    return '收支已排除 $count 筆內部轉帳。';
  }

  @override
  String get agentAnswerFrozenBill => '回答時的帳單';

  @override
  String get agentAnswerCurrentBill => '查看當前帳單';

  @override
  String get agentAnswerBillChanged => '這筆帳單在回答後有修改。';

  @override
  String get agentAnswerBillGone => '原帳單已不在此帳本，這裡保留回答時的記錄。';

  @override
  String get agentAnswerCurrentAmount => '當前金額';

  @override
  String get agentAnswerCurrentAccount => '當前帳戶';

  @override
  String get agentAnswerLegacyEvidence => '這條舊回覆僅保存了查詢條件，可按這些條件查看當前帳單。';

  @override
  String get agentAnswerLookupCurrent => '查詢當前帳單';

  @override
  String get agentAnswerCurrentResults => '按原條件查到的當前帳單';

  @override
  String get agentAnswerSnapshotUnavailable => '無法讀取回答時保存的明細。';

  @override
  String get aiChatStartTitle => '想從哪筆帳聊起？';

  @override
  String get aiChatStartExpense => '本期累計支出';

  @override
  String aiChatStartExpenseCount(int count) {
    return '$count 筆支出';
  }

  @override
  String get aiChatStartTrend => '支出走勢';

  @override
  String get aiChatStartReview => '回顧這段收支';

  @override
  String aiChatStartReviewPrompt(String start, String end) {
    return '請回顧這個帳本從 $start 到 $end 的收支（含首尾兩天）。';
  }

  @override
  String get aiChatStartTopics => '也可以這樣問';

  @override
  String get aiChatStartFood => '餐飲主要花在哪些帳戶？';

  @override
  String aiChatStartFoodPrompt(String start, String end) {
    return '從 $start 到 $end（含首尾兩天），餐飲主要花在哪些帳戶？分別花了多少？';
  }

  @override
  String get aiChatStartCompare => '比上期同期多花了多少？';

  @override
  String aiChatStartComparePrompt(String start, String end) {
    return '請比較這個帳本從 $start 到 $end（含首尾兩天）和上個帳期同期的支出。';
  }

  @override
  String get aiChatStartShopping => '這段時間購物花了多少？';

  @override
  String aiChatStartShoppingPrompt(String start, String end) {
    return '從 $start 到 $end（含首尾兩天），購物一共花了多少？';
  }

  @override
  String get aiChatStartRecord => '記一筆午餐';

  @override
  String get aiChatStartRecordDraft => '記一筆午餐，金額是';

  @override
  String get aiChatStartNoBills => '從第一筆開始';

  @override
  String get aiChatStartNoBillsDetail => '這個帳本還沒有流水。告訴我金額和用途，確認後就能記下第一筆。';

  @override
  String get aiChatStartNoModel => '先選一個文字模型';

  @override
  String get aiChatStartNoModelDetail => '連接文字服務後，AI 助手就能理解你的問題並使用帳本工具。';

  @override
  String get aiChatStartModelSettings => '開啟 AI 服務設定';

  @override
  String get aiChatStartLoadError => '帳本概覽未能載入';

  @override
  String get aiChatStartLoading => '正在讀取帳本…';

  @override
  String get aiChatStartQuickActions => '快捷操作';

  @override
  String get aiChatComposerHint => '問帳本，或記一筆…';

  @override
  String get aiChatRetryAnswer => '重試';

  @override
  String get aiChatPreviousPeriod => '上個月呢？';

  @override
  String get aiChatDiningAccounts => '餐飲按帳戶看';

  @override
  String agentAnswerSnapshotLimit(int saved, int total) {
    return '共符合 $total 筆，已保存回答時最近 $saved 筆的明細。';
  }

  @override
  String get aiChatComposerUnconfigured => '設定文字模型後即可提問';

  @override
  String get aiChatAssistantName => 'AI 助手';

  @override
  String skinCollectionCount(int count) {
    return '$count 款合輯';
  }

  @override
  String skinOwnedCollectionCount(int count) {
    return '已購 · $count 款';
  }

  @override
  String skinUnlockPack(int count, String price) {
    return '解鎖 $count 款 · $price';
  }

  @override
  String skinRestoreOwned(String names) {
    return '已恢復購買，可用合輯為「$names」。';
  }

  @override
  String skinRestoreMissingPack(String name) {
    return '找不到「$name」的購買記錄。請使用購買時的 Apple 帳號重新查詢。';
  }

  @override
  String get skinRedeemDetails => '在 App Store 的系統面板輸入贈送碼，即可解鎖該代碼對應的皮膚合輯。';

  @override
  String get skinPreviewExpand => '全螢幕試用';

  @override
  String get skinPreviewLedger => '範例帳本';

  @override
  String get skinPreviewLight => '淺色';

  @override
  String get skinPreviewDark => '深色';

  @override
  String get skinPreviewLunch => '午餐';

  @override
  String get skinPreviewMetro => '捷運';

  @override
  String get skinPreviewCoffee => '咖啡';

  @override
  String get skinPreviewIncome => '兼職收入';

  @override
  String get cloudVersionRecommendCloudTitle => '建議升級 BeeCount Cloud';

  @override
  String get cloudVersionRequireCloudTitle => '請先升級 BeeCount Cloud';

  @override
  String get cloudVersionRecommendAppTitle => '建議更新 BeeCount App';

  @override
  String get cloudVersionRequireAppTitle => '請先更新 BeeCount App';

  @override
  String get cloudVersionHomePauseCloudTitle => '雲同步已暫停 · 請升級 Cloud';

  @override
  String get cloudVersionHomePauseAppTitle => '雲同步已暫停 · 請更新 App';

  @override
  String cloudVersionRecommendCloudDesc(String target) {
    return '目前 Cloud 低於本版 App 推薦版本（v$target+），部分新功能或同步體驗可能無法使用，建議升級伺服器端。';
  }

  @override
  String cloudVersionRequireCloudDesc(String target) {
    return '目前 Cloud 低於最低要求（v$target+），為避免同步異常已暫停雲同步。本機記帳不受影響，升級伺服器端後點擊重新偵測即可恢復。';
  }

  @override
  String cloudVersionRecommendAppDesc(String target) {
    return '伺服器端已升級至較新版本，建議更新 App 至 v$target+ 以獲得完整配套體驗。';
  }

  @override
  String cloudVersionRequireAppDesc(String server, String target) {
    return '伺服器端 Cloud v$server 要求 App v$target+，目前已暫停雲同步。本機記帳不受影響，更新 App 後即可恢復。';
  }

  @override
  String cloudVersionHomeRecommendCloudDesc(String server, String target) {
    return '目前伺服器端為 v$server，升級至 v$target+ 可搭配新版 App。';
  }

  @override
  String cloudVersionHomePauseCloudDesc(String server, String target) {
    return '目前 Cloud v$server 低於最低要求 v$target。本機記帳不受影響，升級後將自動恢復同步。';
  }

  @override
  String cloudVersionHomeRecommendAppDesc(String server, String target) {
    return '伺服器端已升級至 v$server，建議更新 App 至 v$target+。';
  }

  @override
  String cloudVersionHomePauseAppDesc(String server, String target) {
    return '伺服器端 Cloud v$server 需要 App v$target+。本機記帳不受影響，更新後將自動恢復同步。';
  }

  @override
  String cloudVersionChipMinCloud(String version) {
    return '最低 Cloud v$version+';
  }

  @override
  String cloudVersionChipRecCloud(String version) {
    return '推薦 Cloud v$version+';
  }

  @override
  String cloudVersionChipMinApp(String version) {
    return '最低 App v$version+';
  }

  @override
  String cloudVersionChipRecApp(String version) {
    return '推薦 App v$version+';
  }

  @override
  String get cloudVersionRecheckAction => '重新偵測';

  @override
  String get cloudVersionUpgradeGuideAction => '查看升級說明';

  @override
  String get cloudVersionGoUpdateAction => '前往更新';

  @override
  String get cloudVersionViewAction => '前往查看';

  @override
  String get cloudVersionDismissAction => '知道了';

  @override
  String get cloudVersionUseOfflineAction => '先離線記帳';

  @override
  String get cloudVersionBadgeRecommend => '建議升級';

  @override
  String get cloudVersionBadgeOutdated => '版本過低';

  @override
  String get cloudVersionBadgeUpdateApp => '建議更新 App';

  @override
  String get cloudVersionSyncPausedCloud => '同步已暫停 · 請升級 Cloud';

  @override
  String get cloudVersionSyncPausedApp => '同步已暫停 · 請更新 App';

  @override
  String get cloudVersionMatchedShort => '版本已匹配';

  @override
  String cloudVersionRecheckMatched(String version) {
    return '已偵測到 Cloud v$version，版本已匹配';
  }

  @override
  String get cloudVersionRecheckStillMismatch => '版本仍不匹配，請完成升級後再試';

  @override
  String get cloudVersionRecheckFailed => '暫時無法連線伺服器端，請檢查網路後重試';

  @override
  String cloudTestSuccessVersionMatched(String version) {
    return '連線成功 · BeeCount Cloud v$version（與目前 App 版本已匹配）';
  }

  @override
  String cloudTestVersionRecommendCloud(String version, String target) {
    return '連線成功（BeeCount Cloud v$version），但低於推薦版本 v$target，建議先升級伺服器端。仍可儲存並繼續使用。';
  }

  @override
  String cloudTestVersionRequireCloud(String version, String target) {
    return '已連通 BeeCount Cloud v$version，但低於本版 App 最低要求 v$target。請先升級伺服器端再開啟同步。';
  }

  @override
  String cloudTestVersionRecommendApp(String version, String target) {
    return '連線成功（BeeCount Cloud v$version），伺服器端推薦搭配 App v$target+，建議稍後更新應用程式。';
  }

  @override
  String cloudTestVersionRequireApp(String version, String target) {
    return '已連通 BeeCount Cloud v$version，但伺服器端最低要求 App v$target。請先更新 App 後再同步。';
  }

  @override
  String get accountsEmptyTitle => '開始管理你的資產與負債';

  @override
  String get accountsEmptyDescription => '新增常用帳戶後，即可自動彙總淨資產、追蹤餘額趨勢與多幣別分布。';

  @override
  String get accountsEmptyAction => '新增第一個帳戶';

  @override
  String get headerSkinGroupCommunity => '社群榮譽典藏';

  @override
  String get headerSkinCommunityWoodblockLamp => '青燈刻木';

  @override
  String get headerSkinCommunityHoneyJar => '松間採蜜';

  @override
  String get headerSkinCommunityStarlitHive => '星野歸巢';

  @override
  String get githubCommunityTitle => 'GitHub 社群';

  @override
  String get githubRateLimitUpdateHint => 'GitHub 匿名請求已達速率上限（60 次/小時）。設定唯讀 GitHub Token 可提升至 5,000 次/小時。';

  @override
  String get githubConfigureTokenAction => '設定 Token';

  @override
  String get githubAboutEntrySubtitleWithUpdate => '設定唯讀 Token 解除更新限流，並查看社群貢獻與榮譽';

  @override
  String get githubAboutEntrySubtitleCommunityOnly => '連結唯讀 Token 查看生態專案貢獻與社群榮譽';

  @override
  String get githubAboutEntryExpired => 'Token 已失效，請重新設定';

  @override
  String get githubUpdateBoostedSubtitle => '已啟用 GitHub Token 加速（5,000 次/小時）';

  @override
  String get githubTokenSetupTitle => '設定個人存取權杖 (PAT)';

  @override
  String get githubTokenExpiredTitle => 'Token 已失效';

  @override
  String get githubTokenExpiredTag => '需重新設定';

  @override
  String get githubQuotaAnonTag => '匿名 60/h';

  @override
  String get githubTokenSetupDescWithUpdate => '填寫零寫入權限（公開倉庫唯讀）的 GitHub Token，即可解除檢查更新 403 限流，並自動統計你在 BeeCount 家族全部專案的貢獻與贊助榮譽。';

  @override
  String get githubTokenSetupDescCommunityOnly => '填寫零寫入權限（公開倉庫唯讀）的 GitHub Token，自動統計你在 BeeCount 家族全部專案的貢獻並解鎖對應社群榮譽。';

  @override
  String githubTokenExpiredDesc(String token) {
    return '目前儲存的權杖 $token 已過期或被撤銷，請更換新權杖或清除。';
  }

  @override
  String get githubTokenInputLabel => 'GitHub Personal Access Token';

  @override
  String get githubTokenVerifyAndSave => '驗證並儲存';

  @override
  String get githubTokenVerifying => '正在驗證…';

  @override
  String get githubTokenVerifySuccess => 'GitHub 身分已驗證並儲存';

  @override
  String get githubTokenCreateAction => '前往產生';

  @override
  String get githubTokenSecurityNote => '權杖僅儲存於本機，無須勾選任何寫入權限，絕不上傳雲端同步、匯出設定或寫入日誌。';

  @override
  String get githubTokenInvalidError => 'Token 無效或已過期（HTTP 401/403），請檢查後重試。';

  @override
  String get githubRateLimitedError => '目前 GitHub API 配額已用盡，請稍後再試。';

  @override
  String get githubNetworkError => '無法連線 GitHub，請檢查網路環境後重試。';

  @override
  String get githubRefreshAction => '重新整理資料';

  @override
  String get githubRefreshSuccess => '社群貢獻與配額已更新';

  @override
  String get githubBenefitsTitle => '連結後可獲得';

  @override
  String get githubBenefitQuotaTitle => '檢查更新 API 速率配額';

  @override
  String get githubBenefitReposTitle => '生態專案貢獻彙整';

  @override
  String get githubBenefitReposValue => '6 個關聯倉庫';

  @override
  String get githubBenefitDonationTitle => '專案贊助支持核驗';

  @override
  String get githubBenefitDonationValue => '自動比對支持者名單';

  @override
  String get githubBenefitRewardsTitle => '社群榮譽與典藏皮膚';

  @override
  String get githubBenefitRewardsValue => '光環 · 皮膚 · 落款印';

  @override
  String get githubStarredMain => '已 Star 主倉庫';

  @override
  String get githubNotStarredMain => '未 Star 主倉庫';

  @override
  String get githubApiQuotaLabel => 'API 速率配額（每小時重置）';

  @override
  String get githubContributionsTitle => '生態專案貢獻統計';

  @override
  String githubReposCoverage(int active, int total) {
    return '涵蓋 $active / $total 個倉庫';
  }

  @override
  String get githubStatCommits => 'Commits';

  @override
  String get githubStatMergedPrs => '已合併 PR';

  @override
  String get githubStatIssues => 'Issues 回饋';

  @override
  String get githubContributionsEmpty => '暫未在 BeeCount 及關聯倉庫中檢索到程式碼或 Issue 紀錄。';

  @override
  String get githubDonationTitle => '專案贊助支持';

  @override
  String get githubDonationVerified => '已核驗';

  @override
  String get githubDonationThanks => '感謝你的慷慨支持，每一份心意都在讓蜜蜂記帳走得更穩更遠。';

  @override
  String get githubMaintainerHonorNote => '專案維護者特權：自動享有最高級「蜂巢共創者」榮譽與全部社群典藏獎勵。';

  @override
  String githubDonationNotFound(String login) {
    return '暫未在支持者名單中比對到 @$login。';
  }

  @override
  String get githubDonationRegisterAction => '已贊助？前往登記';

  @override
  String get githubRewardsTitle => '社群榮譽獎勵';

  @override
  String githubRewardsOpenSkins(int count) {
    return '查看典藏皮膚 ($count)';
  }

  @override
  String get githubRewardHaloTitle => '「我的」頁頭像光環與徽章';

  @override
  String get githubRewardHaloDesc => '在個人資料卡展示專屬榮譽光環與身分膠囊';

  @override
  String get githubRewardGreetingTitle => '社群致謝副標題';

  @override
  String get githubRewardGreetingDesc => '在「我的」頁取代預設標語，展示同行紀念語';

  @override
  String get githubRewardPosterChopTitle => '分享海報紙面落款印';

  @override
  String get githubRewardPosterChopDesc => '在分享卡片與年度報告右下角加蓋對應身分方印';

  @override
  String get githubRewardPosterChopPreview => '匯出分享卡片時落款示意';

  @override
  String get githubCurrentTokenLabel => '目前權杖（僅本機）';

  @override
  String get githubUnbindAction => '解除連結';

  @override
  String get githubUnbindTitle => '解除 GitHub 連結';

  @override
  String get githubUnbindMessage => '解除後將清除本機儲存的 Token，已啟用的社群典藏皮膚與榮譽裝飾將自動恢復預設。';

  @override
  String get githubUnbindConfirm => '確認解除';

  @override
  String get githubUnboundToast => '已清除 GitHub Token';

  @override
  String get githubSkinLockedHintIOS => '社群共創榮譽限定';

  @override
  String get githubSkinUnlockAction => '前往社群頁解鎖';

  @override
  String get githubTierCoCreator => '蜂巢共創者';

  @override
  String get githubTierCoreContributor => '核心工蜂';

  @override
  String get githubTierBuilder => '築巢者';

  @override
  String get githubTierHiveGuardian => '蜂巢守護者';

  @override
  String get githubTierGoldPatron => '黃金蜜友';

  @override
  String get githubTierSupporter => '暖心贊助者';

  @override
  String get githubTierStargazer => '社群星友';

  @override
  String githubGreetingMaintainer(String login) {
    return 'BeeCount 建立者 · @$login';
  }

  @override
  String githubGreetingCoCreator(int commits, String amount) {
    return '與蜜蜂記帳共創同行 · $commits 次提交 · 已支持 ¥$amount';
  }

  @override
  String githubGreetingContributor(int commits, int prs) {
    return '感謝你的開源貢獻 · $commits 次提交 · $prs 個 PR';
  }

  @override
  String githubGreetingSupporter(String tier) {
    return '感謝你的溫暖支持 · $tier';
  }

  @override
  String get githubGreetingStargazer => '感謝點亮 Star · 與蜜蜂記帳同行';

  @override
  String get mineProfileBindGitHub => '綁定 GitHub';

  @override
  String get mineProfileBindGitHubSubtitle => '關聯開源貢獻、榮譽光環與典藏皮膚';

  @override
  String get githubHonorTiersAction => '榮譽等級體系';

  @override
  String get githubHonorTiersTitle => '社群榮譽等級體系';

  @override
  String get githubHonorTiersSubtitle => '依程式碼貢獻與專案支持雙軌累計；達成後自動解鎖對應頭像光環、徽章、落款印與典藏皮膚。';

  @override
  String get githubHonorTierCurrentHighest => '目前 · 最高等級';

  @override
  String get githubHonorTierCurrent => '目前等級';

  @override
  String get githubHonorTierUnlocked => '已達成';

  @override
  String get githubHonorRuleBuilder => '生態 6 倉 ≥1 次 Commit 或 ≥1 個已合併 PR（不含 Issue）';

  @override
  String get githubHonorRuleCoreContributor => '≥5 個已合併 PR / ≥20 次 Commit / 跨 ≥2 個生態倉庫';

  @override
  String get githubHonorRuleSupporter => '累計支持 > ¥0（比對支持者名單）';

  @override
  String get githubHonorRuleGoldPatron => '累計支持 ≥ ¥50';

  @override
  String get githubHonorRuleHiveGuardian => '累計支持 ≥ ¥150';

  @override
  String get githubHonorRuleCoCreator => '同時達成程式碼貢獻 + 專案支持，或專案維護者（最高榮譽）';

  @override
  String get githubHonorRewardStargazer => '星點虛線環 · 社群星友徽章';

  @override
  String get githubHonorRewardCode => '青瓷/靛青環 · 解鎖「青燈刻木」皮膚 · 築巢落款印';

  @override
  String get githubHonorRewardDonation => '琥珀金環 · 解鎖「松間採蜜」皮膚 · 暖蜜落款印';

  @override
  String get githubHonorRewardCoCreator => '雙層金青皇冠環 · 解鎖全部 3 套典藏皮膚 · 共創硃砂落款印';

  @override
  String get v4InsightsCustomRangeTitle => '自訂時間';

  @override
  String get v4InsightsCustomPresets => '快捷區間';

  @override
  String get v4InsightsCustomDates => '起止日期';

  @override
  String get v4InsightsCustomStartDate => '開始日期';

  @override
  String get v4InsightsCustomEndDate => '結束日期';

  @override
  String get v4InsightsCustomApply => '套用';

  @override
  String get v4InsightsPresetLast7Days => '近 7 天';

  @override
  String get v4InsightsPresetLast30Days => '近 30 天';

  @override
  String get v4InsightsPresetThisQuarter => '本季度';

  @override
  String get v4InsightsPresetLastQuarter => '上季度';

  @override
  String get v4InsightsPresetLast6Months => '近半年';

  @override
  String get v4InsightsPresetLastYear => '近一年';

  @override
  String v4InsightsCustomSpanDays(int count) {
    return '共 $count 天';
  }

  @override
  String v4InsightsCustomHintDay(int count) {
    return '已選 $count 天 · 趨勢圖將按天顯示';
  }

  @override
  String v4InsightsCustomHintMonth(int count) {
    return '已選 $count 天 · 趨勢圖將自動按月彙總';
  }

  @override
  String v4InsightsCustomHintYear(int count) {
    return '已選 $count 天 · 趨勢圖將自動按年彙總';
  }

  @override
  String get v4InsightsCustomInvalidOrder => '開始日期不能晚於結束日期';

  @override
  String get v4InsightsCustomFutureDate => '結束日期不能晚於今天';

  @override
  String get v4InsightsBucketDay => '按天';

  @override
  String get v4InsightsBucketMonth => '按月';

  @override
  String get v4InsightsBucketYear => '按年';

  @override
  String get v4InsightsAverageCustomDays => '按自訂區間內截至今天已發生的天數計算，沒有記帳的日期也計入；不包含未來日期。';

  @override
  String get v4InsightsCustomPosterSubtitle => '自訂區間收支總結';

  @override
  String get pollEntryTitle => '產品投票';

  @override
  String pollEntryPendingMulti(int count) {
    return '有 $count 份調研進行中 · 期待你的聲音';
  }

  @override
  String get pollEntryAllCompleted => '已完成全部調研 · 可隨時查看';

  @override
  String get pollBadgeOngoing => '進行中';

  @override
  String pollBadgePendingCount(int count) {
    return '$count 項待參與';
  }

  @override
  String get pollBadgePending => '待參與';

  @override
  String get pollBadgeVoted => '已參與';

  @override
  String get pollBannerAction => '去投票';

  @override
  String pollBannerMetaMulti(int count) {
    return '官方投票 · 共 $count 份進行中';
  }

  @override
  String get pollBannerMetaLongTerm => '官方投票 · 長期開放';

  @override
  String pollBannerMetaDeadline(String date) {
    return '官方投票 · $date 截止';
  }

  @override
  String pollSheetTitle(int count) {
    return '進行中的投票 ($count)';
  }

  @override
  String get pollMetaLongTerm => '長期開放';

  @override
  String pollMetaDeadline(String date) {
    return '$date 截止';
  }

  @override
  String get pollLoadFailed => '無法載入投票頁，請檢查網路或使用瀏覽器開啟';

  @override
  String get creditStatementDueTitle => '本期應還';

  @override
  String creditStatementBilledRange(String range) {
    return '$range · 已出帳';
  }

  @override
  String creditStatementDatesShort(String billingDate, String dueDate) {
    return '結帳日 $billingDate · 繳款日 $dueDate';
  }

  @override
  String creditStatementBillDateOnly(String billingDate) {
    return '結帳日 $billingDate';
  }

  @override
  String creditStatementDatesMonthly(int billingDay, int dueDay) {
    return '結帳日 每月$billingDay日 · 繳款日 每月$dueDay日';
  }

  @override
  String creditStatementBillingDayOnly(int billingDay) {
    return '結帳日 每月$billingDay日';
  }

  @override
  String creditStatementDaysLeft(int days) {
    return '剩 $days 天';
  }

  @override
  String get creditStatementDueTodayShort => '今日繳款';

  @override
  String get creditStatementPaidOff => '已繳清';

  @override
  String get creditStatementDetailsShort => '明細';

  @override
  String creditStatementUnbilledHint(String amount) {
    return '未出帳消費 $amount（計入下期）';
  }

  @override
  String get creditStatementNoUnbilledHint => '結帳日後暫無新增未出帳消費';

  @override
  String get creditStatementRuleButton => '口徑';

  @override
  String get creditStatementExpandBreakdown => '查看本期明細';

  @override
  String get creditStatementCollapseBreakdown => '收起本期明細';

  @override
  String get creditStatementCarryover => '上期結轉';

  @override
  String get creditStatementOpeningOverpayment => '期初溢繳款';

  @override
  String get creditStatementCycleExpense => '本期消費';

  @override
  String get creditStatementCashOutSublabel => '其中含預借現金 / 轉出';

  @override
  String get creditStatementCashOutBadge => '單獨標註';

  @override
  String get creditStatementCycleRefund => '本期退款';

  @override
  String get creditStatementCycleRepayment => '週期內還款';

  @override
  String get creditStatementTotalDue => '本期應還合計';

  @override
  String get creditStatementRuleSummaryPrefix => '歸屬規則：';

  @override
  String get creditStatementRuleModify => '修改';

  @override
  String get creditStatementIssued => '出帳金額';

  @override
  String get creditStatementPaidSince => '出帳後已還';

  @override
  String get creditStatementRemaining => '預計待還';

  @override
  String get creditStatementAllocation => '核對還款歸屬';

  @override
  String get creditStatementAllocationHelp => '出帳後轉入本卡的款項預設抵扣本期，退款預設不抵扣。可修改每筆計入本期的金額，跨期或溢繳部分填 0 或扣除後填寫。僅儲存在本機，不修改原帳單。';

  @override
  String get creditStatementActual => '實際出帳';

  @override
  String get creditStatementEstimate => '流水估算';

  @override
  String get creditStatementEditActual => '填寫實際出帳';

  @override
  String get creditStatementResetActual => '恢復估算';

  @override
  String get creditStatementConfirmPaid => '確認已還清';

  @override
  String get creditStatementUndoPaid => '撤銷還清確認';

  @override
  String get creditStatementConfirmedPaid => '已確認還清';

  @override
  String get creditStatementActualRemaining => '本期待還';

  @override
  String get creditStatementAdjustmentScope => '僅對本機本期帳單生效，不修改交易或帳戶餘額。';

  @override
  String get creditStatementAmountHelp => '請填銀行出帳時的總額。已歸屬本期的還款會自動抵扣。';

  @override
  String get creditStatementPaidHelp => '確認銀行帳單已結清後，本期待還將顯示為 0，並停止本期提醒。不會新增還款紀錄。';

  @override
  String get creditStatementInvalidAmount => '請輸入非負金額，最多兩位小數';

  @override
  String get creditStatementApplyAmount => '計入本期';

  @override
  String get creditStatementPastDue => '已過還款日';

  @override
  String get creditStatementDisclaimer => '依結帳日與已記流水估算，出帳後轉入本卡的款項預設計入已還，實際應還以銀行為準。';

  @override
  String get creditStatementLoadFailed => '本期帳單載入失敗';

  @override
  String get creditStatementLoadFailedDetail => '總欠款不受影響，可重試讀取本地帳期統計。';

  @override
  String get creditBillingDayRuleTitle => '結帳日當天消費歸屬';

  @override
  String get creditBillingDayRuleNextCycle => '計入下期（預設）';

  @override
  String get creditBillingDayRuleCurrentCycle => '計入本期';

  @override
  String get creditBillingDayRuleNextCycleShort => '結帳日當天計入下期';

  @override
  String get creditBillingDayRuleCurrentCycleShort => '結帳日當天計入本期';

  @override
  String get creditBillingDayRuleNeedDay => '請先選擇結帳日後再設定當天消費歸屬。';

  @override
  String creditBillingDayRuleNextCycleDesc(int day) {
    return '結帳日（每月$day日）當天消費計入下一帳期，符合多數銀行規則。';
  }

  @override
  String creditBillingDayRuleCurrentCycleDesc(int day) {
    return '結帳日（每月$day日）當天消費計入當期帳單。';
  }

  @override
  String get creditDetailLimitAndAccount => '額度與帳戶';

  @override
  String get creditDetailAccountInfo => '帳戶資訊';

  @override
  String creditDetailUsedPercent(String percent) {
    return '已用 $percent';
  }

  @override
  String get creditDetailTotalDebtNetWorth => '目前總欠款（計入淨資產）';

  @override
  String get creditDetailOverpaymentNetWorth => '目前溢繳款（計入淨資產）';

  @override
  String get creditDetailUnbilledNextCycle => '未出帳消費（計入下期）';

  @override
  String get creditDetailUnbilledLabel => '未出帳消費';

  @override
  String get creditDetailUnbilledNone => '暫無';

  @override
  String get creditDetailTotalDebtLabel => '目前總欠款';

  @override
  String get creditDetailCardNoteLabel => '卡片備註';

  @override
  String get creditDetailPaymentDueLabel => '繳款日';

  @override
  String get creditDetailSetBillingDayPrompt => '設定結帳日後可自動計算本期應還';

  @override
  String get creditDetailSetBillingDayAction => '去設定';

  @override
  String get creditDetailEstimateFootnote => '估算可用與本期應還均依已記流水計算，實際以銀行為準。';

  @override
  String get creditDetailStatementFootnote => '依已記流水估算，實際應還以銀行為準。';

  @override
  String get creditDetailStatementFallbackError => '本期帳單計算失敗，已回退顯示總欠款';

  @override
  String creditDetailDatesCompact(int billingDay, int dueDay) {
    return '每月$billingDay日結帳 · $dueDay日繳款';
  }

  @override
  String creditDetailBillingDayCompact(int billingDay) {
    return '每月$billingDay日結帳';
  }

  @override
  String get creditDetailRuleCurrentPill => '結帳日計入本期';

  @override
  String creditDetailPaymentDayCountdown(int day, String countdown) {
    return '每月$day日 · $countdown';
  }

  @override
  String get creditCardBillingDayRequired => '請選擇帳單日';

  @override
  String get creditCardPaymentDueDayRequired => '請選擇還款日';

  @override
  String get creditCardDaysSoftHint => '補充帳單日與還款日，以啟用本期帳單與還款提醒';

  @override
  String get creditDetailBillingDayMissingTitle => '未設定結帳日，本期帳單未啟用';

  @override
  String get creditDetailBillingDayMissingBody => '目前僅顯示總欠款；補充結帳日與還款日後，即可自動計算本期應還並開啟還款提醒。';

  @override
  String get creditDetailPaymentDueMissingTitle => '未設定還款日，還款提醒未啟用';

  @override
  String get creditDetailPaymentDueMissingBody => '補充還款日後，可顯示還款倒數並開啟到期還款提醒。';

  @override
  String get creditListBillingDayMissingTag => '未設結帳日 ›';

  @override
  String get creditListPaymentDueMissingTag => '未設還款日 ›';

  @override
  String categoryPickerUseParent(String name) {
    return '使用「$name」';
  }

  @override
  String get analyticsCategoryUnspecified => '未細分';

  @override
  String get categoryDetailBackToFamily => '檢視全部';

  @override
  String get categoryDetailDirectOnlyHint => '僅一級直屬交易';

  @override
  String get updateBannerAction => '去更新';

  @override
  String updateAvailablePill(String version) {
    return '新版本 $version';
  }

  @override
  String get agentRecordNotSaved => '這筆帳未寫入帳本，請重試。';

  @override
  String get aiCloudConsentRequired => '請在 AI 設定中選擇雲端服務商並同意資料共享。';

  @override
  String get aiOnDeviceProvider => '本機';

  @override
  String aiOnDeviceModelSize(String size) {
    return '文字模型 · 約 $size';
  }

  @override
  String aiOnDeviceBaseSize(String size) {
    return '基礎模型 · 約 $size';
  }

  @override
  String get aiOnDeviceBaseRemoveConfirm => '移除基礎模型後，本機文字對話和圖片理解會暫停使用。重新下載後可繼續使用。';

  @override
  String get aiOnDeviceVisionTitle => '視覺擴充';

  @override
  String aiOnDeviceVisionSize(String size) {
    return '約 $size · 與基礎模型搭配使用';
  }

  @override
  String get aiOnDeviceVisionNeedsBase => '請先下載基礎模型';

  @override
  String get aiOnDeviceVisionDownload => '下載視覺擴充';

  @override
  String get aiOnDeviceVisionTest => '測試圖片理解';

  @override
  String get aiOnDeviceVisionTestPassed => '測試通過，本機模型已辨識示例圖片。';

  @override
  String get aiOnDeviceVisionRemove => '移除視覺擴充';

  @override
  String get aiOnDeviceVisionRemoveConfirm => '移除視覺擴充後，本機圖片理解會暫停使用。重新下載後可繼續使用。';

  @override
  String get aiOnDeviceVisionChooseHint => '在「能力綁定 → 圖片理解」選擇本機後，可離線辨識照片中的帳單。';

  @override
  String get aiOnDeviceVisionRecovery => '本機圖片理解暫時無法使用。請在 AI 設定中檢查基礎模型和視覺擴充，或選擇其他圖片服務商。';

  @override
  String get aiOnDeviceInvalidImage => '無法讀取這張圖片，請換一張重試。';

  @override
  String aiOnDeviceSpeechSize(String size) {
    return '語音模型 · 約 $size';
  }

  @override
  String get aiOnDeviceSpeechDownload => '下載語音模型';

  @override
  String get aiOnDeviceSpeechTest => '測試語音轉文字';

  @override
  String aiOnDeviceSpeechTestPassed(String transcript) {
    return '範例轉寫：$transcript';
  }

  @override
  String get aiOnDeviceSpeechRemove => '移除語音模型';

  @override
  String get aiOnDeviceSpeechRemoveConfirm => '移除後，本機語音轉文字會暫停使用。重新下載後可繼續使用。';

  @override
  String get aiOnDeviceSpeechChooseHint => '在「能力綁定 → 語音轉文字」選擇本機。將「文字對話」也選為本機，即可離線完成語音記帳。';

  @override
  String get aiOnDeviceSpeechRecovery => '本機語音轉文字暫時無法使用。請在 AI 設定中檢查語音模型，或選擇其他語音服務商。';

  @override
  String get aiOnDeviceInvalidAudio => '無法讀取這段錄音，請重新錄製。';

  @override
  String get aiOnDevicePending => '待下載';

  @override
  String get aiOnDeviceDownloading => '正在下載模型';

  @override
  String get aiOnDevicePaused => '下載已暫停';

  @override
  String get aiOnDeviceVerifying => '正在驗證模型檔案';

  @override
  String get aiOnDeviceReady => '可使用';

  @override
  String get aiOnDeviceDownloadFailed => '下載中斷，請檢查網路後繼續。';

  @override
  String get aiOnDeviceIntegrityFailed => '模型檔案驗證失敗，請重新下載。';

  @override
  String get aiOnDeviceStorageFailed => '無法存取模型，請檢查裝置空間後重試。';

  @override
  String get aiOnDeviceDownload => '下載模型';

  @override
  String get aiOnDeviceResume => '繼續下載';

  @override
  String get aiOnDevicePause => '暫停';

  @override
  String get aiOnDeviceRemove => '移除模型';

  @override
  String get aiOnDeviceRemoveConfirm => '移除模型會釋放儲存空間。若已選用本機，重新下載後可繼續使用，也可以手動切換服務商。';

  @override
  String get aiOnDeviceTest => '測試模型';

  @override
  String get aiOnDeviceTestPassed => '測試通過，本機模型已完成範例工具呼叫。';

  @override
  String get aiOnDeviceDownloadHint => '安裝模型後，文字對話可在離線時執行。';

  @override
  String get aiOnDeviceChooseHint => '在「能力綁定 → 文字對話」選擇本機後，AI 助手會使用此模型。';

  @override
  String get aiOnDeviceUnsupported => '目前裝置或 App 版本無法執行本機模型。';

  @override
  String get aiOnDeviceRecovery => '本機模型無法使用。請在 AI 設定中檢查模型，或選擇其他文字服務商。';

  @override
  String get aiOnDeviceContextTooLong => '這次對話超出本機模型的處理長度。請縮短問題或開啟新對話。';

  @override
  String get aiOnDeviceTimedOut => '本機模型處理逾時，請重試。';

  @override
  String get aiOnDeviceFailed => '本機模型未能完成這次請求，請重試。';

  @override
  String get aiOnDeviceSourceTitle => '下載源';

  @override
  String aiOnDeviceSourceRow(String source) {
    return '$source · 連不上時換下一個站點';
  }

  @override
  String get aiOnDeviceSourceAutomatic => '自動';

  @override
  String get aiOnDeviceSourceAutomaticHint => '優先使用上次連通的站點';

  @override
  String get aiOnDeviceSourceModelScope => '魔搭 ModelScope';

  @override
  String get aiOnDeviceSourceModelScopeHint => '國內網路可以直接連線';

  @override
  String get aiOnDeviceSourceHuggingFace => 'Hugging Face';

  @override
  String get aiOnDeviceSourceHuggingFaceHint => '模型原作者發布的站點';

  @override
  String aiOnDeviceConnectingSource(String source) {
    return '正在連接 $source…';
  }

  @override
  String aiOnDeviceDownloadSource(String source) {
    return '下載源: $source';
  }

  @override
  String get smartBillingGroupAiAndTasks => 'AI 與任務';

  @override
  String get smartBillingGroupExecution => '辨識與入帳';

  @override
  String get smartBillingGroupAutomation => '自動記帳';

  @override
  String get smartBillingGroupPreferences => '記帳偏好';

  @override
  String get smartBillingGroupGuide => '使用指南';

  @override
  String get smartBillingGuideAccordionTitle => '觸發方式說明';

  @override
  String get smartBillingGuideAccordionSubtitle => '長按底部「記帳」可使用拍照、相簿、語音記帳';

  @override
  String get smartBillingBackgroundModeTitle => '背景辨識';

  @override
  String get smartBillingBackgroundModeDesc => '開啟後無需等待，辨識完成時通知';

  @override
  String get smartBillingReviewModeTitle => '入帳前確認';

  @override
  String get smartBillingReviewModeDesc => '關閉時依各自的記帳規則處理';

  @override
  String get smartBillingModeSummaryDefault => '目前生效：前景辨識 · 自動入帳（預設）\n辨識後自動入帳。如有疑似重複，整批轉為待確認。等待時可點「轉入背景」。';

  @override
  String get smartBillingModeSummaryBgAuto => '目前生效：背景靜默執行 · 自動入帳\n完成後通知。如有疑似重複，整批轉為待確認。失敗的任務可在任務中心重試。';

  @override
  String get smartBillingModeSummaryFgReview => '目前生效：前景辨識 · 先入待確認區\n辨識完成後不直接寫入帳本，統一進入任務中心待確認區核對後一鍵或編輯入帳。';

  @override
  String get smartBillingModeSummaryBgReview => '目前生效：背景靜默執行 · 待確認區核對\n提交即返不阻塞，背景完成後首頁提醒；集中核對原圖/原文後一鍵或編輯入帳。';

  @override
  String get smartBillingNoTasks => '暫無待辦';

  @override
  String smartBillingIssues(int count) {
    return '$count 項異常';
  }

  @override
  String get smartBillingPermissionMissing => '缺少權限';

  @override
  String smartBillingRecurringActiveCount(int count) {
    return '已啟用 $count 項';
  }

  @override
  String smartBillingReminderDaily(String time) {
    return '每天 $time';
  }

  @override
  String get smartBillingBackgroundEnabled => '送出後即可離開，完成後通知';

  @override
  String get smartBillingReviewEnabled => '先在任務中心核對，再入帳';

  @override
  String get smartBillingReviewPageRules => '頁面規則的自動入帳也需確認。';

  @override
  String get smartBillingAiStatusEnabled => '已啟用';

  @override
  String get smartBillingAiStatusDisabled => '未啟用';

  @override
  String get smartBillingAutoStatusOn => '已開啟';

  @override
  String get smartBillingAutoStatusOff => '未開啟';

  @override
  String get aiTaskCenterTitle => 'AI 任務中心';

  @override
  String get aiTaskCenterSubtitle => '檢視背景進度、待確認帳單與近 7 天紀錄';

  @override
  String aiTaskBadgePending(int count) {
    return '$count 筆待確認';
  }

  @override
  String aiTaskBadgeRunning(int count) {
    return '$count 項辨識中';
  }

  @override
  String aiTaskBadgeFailed(int count) {
    return '$count 項未完成';
  }

  @override
  String get aiTaskBadgeHistory => '近 7 天紀錄';

  @override
  String get aiTaskTabPending => '待確認';

  @override
  String get aiTaskTabRunning => '進行中';

  @override
  String get aiTaskTabAnomaly => '異常';

  @override
  String get aiTaskTabDone => '已處理';

  @override
  String aiTaskHomeBannerPendingTitle(int count) {
    return '$count 筆 AI 帳單待確認';
  }

  @override
  String get aiTaskHomeBannerPendingDetail => '點擊核對原圖、語音原文與分類後入帳';

  @override
  String aiTaskHomeBannerPendingWithRunning(int runningCount) {
    return '另有 $runningCount 項正在背景辨識 · 核對後入帳';
  }

  @override
  String aiTaskHomeBannerRunningTitle(int count) {
    return 'AI 正在背景辨識（$count）';
  }

  @override
  String aiTaskHomeBannerRunningDetail(String source) {
    return '$source · 可繼續瀏覽或記其他帳';
  }

  @override
  String aiTaskHomeBannerFailedTitle(int count) {
    return '$count 項 AI 辨識未完成';
  }

  @override
  String get aiTaskHomeBannerFailedDetail => '可一鍵重新辨識或帶原圖手動補記';

  @override
  String get aiTaskHomeBannerGoReview => '去確認';

  @override
  String get aiTaskHomeBannerView => '檢視';

  @override
  String get aiTaskSourceImage => '相簿圖片';

  @override
  String get aiTaskSourceCamera => '拍照記帳';

  @override
  String get aiTaskSourceVoice => '語音記帳';

  @override
  String get aiTaskSourceScreenshot => '自動截圖';

  @override
  String get aiTaskSourceShare => '分享圖片';

  @override
  String get aiTaskSourceShortcut => '捷徑指令';

  @override
  String aiTaskStageQueued(int ahead) {
    return '排隊等待中（前方還有 $ahead 項）';
  }

  @override
  String get aiTaskStagePreparing => '正在準備辨識資料…';

  @override
  String get aiTaskStageTranscribing => '正在將語音轉為文字…';

  @override
  String get aiTaskStageInferring => 'AI 正在解析帳單內容…';

  @override
  String get aiTaskStageMatching => '正在配對分類與帳戶…';

  @override
  String get aiTaskRunningHintReview => '完成後將放入待確認區，可安全離開目前頁面';

  @override
  String get aiTaskRunningHintAuto => '可以離開目前頁面。完成後自動入帳並通知，如有疑似重複，整批待確認。';

  @override
  String get aiTaskQueueSerialHint => '串行執行，保護本機記憶體穩定';

  @override
  String get aiTaskEvidenceImageTitle => '已暫存原始憑證圖片';

  @override
  String get aiTaskEvidenceImageSubtitle => '點擊放大核對原圖 · 入帳自動附為附件';

  @override
  String get aiTaskEvidenceImageNoAttach => '點擊放大核對原圖';

  @override
  String get aiTaskEvidenceVoiceSubtitle => '語音轉寫原文 · 核對後可直接入帳';

  @override
  String get aiTaskEvidenceTextSubtitle => '捷徑傳入原文';

  @override
  String get aiTaskWarningFallbackCategory => '預設分類';

  @override
  String get aiTaskWarningMissingAccount => '未配對帳戶';

  @override
  String get aiTaskWarningMissingRate => '外幣暫缺匯率（1:1 暫記）';

  @override
  String get aiTaskWarningPossibleDuplicate => '疑似重複帳單';

  @override
  String get aiTaskWarningLedgerMissing => '目標帳本已失效，請修改';

  @override
  String get aiTaskActionConfirm => '確認入帳';

  @override
  String aiTaskActionConfirmSelected(int count) {
    return '確認勾選（$count筆）';
  }

  @override
  String get aiTaskActionConfirmAll => '全部確認入帳';

  @override
  String get aiTaskActionEdit => '修改';

  @override
  String get aiTaskActionDiscard => '忽略';

  @override
  String get aiTaskActionDiscardGroup => '忽略整組';

  @override
  String get aiTaskActionCancel => '取消任務';

  @override
  String get aiTaskActionRetry => '重新辨識';

  @override
  String get aiTaskActionManualBook => '手動補記';

  @override
  String get aiTaskActionDelete => '刪除';

  @override
  String get aiTaskActionClearDone => '清空紀錄';

  @override
  String get aiTaskActionMoveToBackground => '轉入背景';

  @override
  String get aiTaskActionViewOriginal => '看原圖';

  @override
  String aiTaskBatchSummary(int count) {
    return '已選 $count 筆待確認';
  }

  @override
  String get aiTaskBatchSub => '確認後寫入帳本並同步';

  @override
  String get aiTaskConfirmAllDialogTitle => '全部確認入帳？';

  @override
  String aiTaskConfirmAllDialogBody(int count) {
    return '將把目前 $count 筆待確認草稿寫入對應帳本並觸發同步。';
  }

  @override
  String get aiTaskStatusFailedBadge => '辨識失敗';

  @override
  String get aiTaskStatusNoBillBadge => '未偵測到帳單';

  @override
  String get aiTaskStatusConfirmedBadge => '已確認入帳';

  @override
  String get aiTaskStatusAutoBookedBadge => '自動入帳';

  @override
  String get aiTaskStatusDiscardedBadge => '已忽略';

  @override
  String get aiTaskStatusCancelledBadge => '已取消';

  @override
  String get aiTaskNoBillReason => '未偵測到有效支付帳單（可能是非帳單截圖或錄音不清）';

  @override
  String get aiTaskDoneRetentionHint => '本機保留 7 天，過期自動清理暫存檔案';

  @override
  String get aiTaskEmptyPendingTitle => '暫無待確認帳單';

  @override
  String get aiTaskEmptyPendingDescReview => '新的 AI 辨識完成後會出現在這裡，核對後可一鍵入帳或進完整記帳頁修改。';

  @override
  String get aiTaskEmptyPendingDescAuto => '如需先核對帳單，可在智慧記帳中開啟「入帳前確認」。';

  @override
  String get aiTaskEmptyRunningTitle => '目前沒有進行中的辨識任務';

  @override
  String get aiTaskEmptyRunningDesc => '開啟「背景辨識」後，圖片和語音任務會在這裡依序處理。';

  @override
  String get aiTaskEmptyAnomalyTitle => '暫無異常或未辨識任務';

  @override
  String get aiTaskEmptyAnomalyDesc => '背景逾時、失敗或未辨識出帳單的項目會暫存於此，方便重跑或帶原圖補記。';

  @override
  String get aiTaskEmptyDoneTitle => '近 7 天暫無已處理紀錄';

  @override
  String get aiTaskEmptyDoneDesc => '已確認入帳、背景自動入帳及已忽略的任務會在這裡保留 7 天。';

  @override
  String get aiTaskToastQueuedReview => '已轉入背景辨識，完成後將放入待確認區';

  @override
  String get aiTaskToastQueuedAuto => '已轉入背景。如有疑似重複，整批待確認，否則自動入帳並通知。';

  @override
  String aiTaskToastConfirmedCount(int count) {
    return '已確認入帳 $count 筆';
  }

  @override
  String aiTaskToastConfirmedPartial(int confirmed, int skipped) {
    return '已確認 $confirmed 筆，跳過 $skipped 筆異常項';
  }

  @override
  String get aiTaskToastDiscarded => '已忽略並清理暫存檔案';

  @override
  String get aiTaskToastRetried => '已重新加入背景辨識佇列';

  @override
  String get aiTaskToastRetryMediaMissing => '原始憑證檔案已失效，請手動補記';

  @override
  String get aiTaskToastCancelled => '已取消該辨識任務';

  @override
  String get aiTaskToastDoneCleared => '已清空歷史紀錄';

  @override
  String aiTaskToastPendingReady(int count) {
    return 'AI 辨識完成，有 $count 筆帳單待確認';
  }

  @override
  String aiTaskToastAutoBooked(String amount) {
    return '背景自動記帳成功：$amount';
  }

  @override
  String get aiTaskToastFailed => '背景辨識未完成，可在任務中心重試';

  @override
  String aiTaskEditorBannerVoice(String text) {
    return '語音原文：$text';
  }

  @override
  String aiTaskEditorBannerImage(String source) {
    return '已關聯$source原始憑證，儲存後自動作為附件';
  }

  @override
  String aiTaskEditorBannerText(String text) {
    return '辨識原文：$text';
  }

  @override
  String get aiTaskNotifyChannelName => 'AI 辨識任務通知';

  @override
  String get aiTaskNotifyChannelDesc => '背景 AI 辨識進度、待確認提醒與自動記帳結果';

  @override
  String get aiTaskBgServiceTitle => '蜜蜂記帳正在辨識帳單';

  @override
  String aiTaskBgServiceBody(int count) {
    return '背景佇列剩餘 $count 項任務，完成後將自動停止';
  }

  @override
  String aiTaskNotifyPendingTitle(int count) {
    return '$count 筆 AI 帳單待確認';
  }

  @override
  String aiTaskNotifyPendingBody(String amount, String note) {
    return '金額 $amount · $note，點擊進入任務中心核對';
  }

  @override
  String get aiTaskNotifyTapToReview => '點擊開啟 AI 任務中心核對並入帳';

  @override
  String get aiTaskNotifyIosPausedTitle => '背景辨識已暫存';

  @override
  String get aiTaskNotifyIosPausedBody => '受系統背景時長限制，下次開啟蜜蜂記帳將自動繼續辨識';

  @override
  String get aiTaskErrorInterrupted => '應用程式在辨識途中被系統關閉，可點擊重新辨識';

  @override
  String get aiTaskErrorMediaMissing => '原始圖片或錄音檔案已不存在';

  @override
  String get aiTaskAccountUnmatched => '未指定帳戶';

  @override
  String get storageAiTaskCache => 'AI 任務暫存檔案';

  @override
  String storageClearAiTaskCacheMessage(String size) {
    return '將清理已完成或過期的 AI 任務暫存檔案（$size），不會影響進行中或待確認的任務。';
  }

  @override
  String get accountTypeDeposit => '定期存款';

  @override
  String get loanOverpayment => '貸款溢繳';

  @override
  String get accountGroupDaily => '日常資金';

  @override
  String get accountGroupLiability => '信用與負債';

  @override
  String get accountGroupInvestment => '投資與儲蓄';

  @override
  String get accountGroupFixedReceivable => '固定與應收';

  @override
  String get accountExcludeFromTotal => '不計入總資產';

  @override
  String get accountExcludeFromTotalDesc => '開啟後該帳戶餘額不計入淨資產、總資產/總負債、資產構成與淨值趨勢，仍可正常記帳和轉帳';

  @override
  String get accountExcludedTag => '不計入';

  @override
  String accountMoreAccountsCount(int count) {
    return '更多帳戶 +$count';
  }

  @override
  String get accountGroupCollapsedHint => '預設摺疊';

  @override
  String get accountReconcileUpdateMarketValue => '更新市值';

  @override
  String get accountReconcileUpdateValuation => '更新估值';

  @override
  String get accountReconcileUpdateDebt => '更新欠款';

  @override
  String get accountReconcileAdjustBalance => '校準餘額';

  @override
  String get accountReconcileActionRepay => '還本/轉帳';

  @override
  String get accountReconcileActionCollect => '收款/借出';

  @override
  String accountReconcileTargetLedger(String name) {
    return '帳本: $name';
  }

  @override
  String get accountReconcileSelectLedger => '選擇平帳流水記入的帳本';

  @override
  String accountReconcileCategoryChip(String name) {
    return '分類: $name';
  }

  @override
  String get accountReconcileExcludeStats => '不計入收支';

  @override
  String get accountReconcileExcludeBudget => '不計入預算';

  @override
  String get accountReconcileLoanInputHint => '直接輸入目前剩餘欠款正數，系統內部自動按負債記錄。';

  @override
  String accountReconcileLoanOverpayNotice(String amount) {
    return '目前貸款帳戶餘額已轉正（$amount），將作為正資產統計，不會沖抵其他負債。';
  }

  @override
  String accountBalanceAdjustmentNote(String oldBalance, String newBalance) {
    return '平帳：$oldBalance → $newBalance';
  }

  @override
  String get accountTypeSwitchAssetOnlyHint => '資產類可自由切換，禁止與負債跨向互改';

  @override
  String get accountTypeSwitchLiabilityOnlyHint => '負債類禁止直接改為資產類帳戶';

  @override
  String accountLegacyFlowBannerTitle(int count, String delta) {
    return '升級核對：偵測到 $count 筆歷史遺留流水（$delta）';
  }

  @override
  String get accountLegacyFlowBannerBody => '已開啟雲端同步，為防止多裝置重複扣減未自動改寫初始基準，請一鍵確認：';

  @override
  String accountLegacyFlowKeepOld(String amount) {
    return '保持原估值 $amount';
  }

  @override
  String accountLegacyFlowRecalc(String amount) {
    return '按流水重算 $amount';
  }

  @override
  String get accountSharedBalanceHidden => '共享可用';

  @override
  String accountReconcileCreateDescExcludeBoth(String category) {
    return '同時新增一筆「$category」流水留痕，不計入收支與預算統計。';
  }

  @override
  String accountReconcileCreateDescExcludeStats(String category) {
    return '同時新增一筆「$category」流水，不計入收支統計，計入預算統計。';
  }

  @override
  String accountReconcileCreateDescExcludeBudget(String category) {
    return '同時新增一筆「$category」流水，計入收支統計，不計入預算統計。';
  }

  @override
  String accountReconcileCreateDescIncludeBoth(String category) {
    return '同時新增一筆「$category」流水，計入收支和預算統計。';
  }

  @override
  String get accountReconcileNoWritableLedgerHint => '目前無自有可寫帳本，暫僅支援「僅修改餘額」；建立個人帳本後可產生平帳流水。';

  @override
  String get accountDetailNoOwnedLedgerHint => '目前無自有可寫帳本，請先建立個人帳本後再記錄該帳戶流水。';

  @override
  String get accountIncludedInNetWorth => '該帳戶餘額計入淨資產、總資產/總負債、資產構成與淨值趨勢';

  @override
  String get v4AssetsHiddenAllExcluded => '以下隱藏帳戶均不計入淨資產';

  @override
  String get v4AssetsHiddenPartialIncluded => '未設為不計入的隱藏帳戶仍計入淨資產';

  @override
  String get widgetGuideExpand => '展開步驟';

  @override
  String get widgetGuideCollapse => '收起';

  @override
  String get widgetAndroidRomTip => '小米澎湃 OS / MIUI 提示：若首頁未見「蜜蜂記帳」，請點擊右上角「全部」→ 底部「Android 小工具」尋找。';

  @override
  String get widgetCategoryAll => '全部';

  @override
  String get widgetCategoryFlow => '收支明細';

  @override
  String get widgetCategoryAsset => '資產預算';

  @override
  String get widgetCategoryHabit => '快捷與習慣';

  @override
  String get widgetHotzoneGlance => '點擊左半記支出 · 右半記收入';

  @override
  String get widgetHotzoneQuickAdd => '輕點卡片直接記一筆支出';

  @override
  String get widgetHotzoneDashboard => '上方看明細 · 底部按鈕記一筆';

  @override
  String get widgetHotzoneNetWorth => '輕點開啟資產帳戶總覽';

  @override
  String get widgetHotzoneBudget => '輕點開啟預算管理詳情';

  @override
  String get widgetHotzoneRecent => '輕點回到帳單明細頁';

  @override
  String get widgetHotzoneRhythm => '輕點查看統計洞察圖表';

  @override
  String get widgetHotzoneBeeTrail => '輕點記一筆點亮今日蜂巢';

  @override
  String get widgetStageWallpaper => '桌面桌布';

  @override
  String get widgetStageWhite => '純白底';

  @override
  String widgetGridLabel(String grid) {
    return '桌面網格 $grid';
  }

  @override
  String get widgetRhythmLess => '少';

  @override
  String get widgetRhythmMore => '多';

  @override
  String get widgetBeeTrailActive => '連記中';

  @override
  String widgetRecentCount(int count) {
    return '近 $count 筆';
  }

  @override
  String widgetBudgetDaysLeft(int days) {
    return '剩 $days 天';
  }

  @override
  String get assetCompositionByType => '按類型';

  @override
  String get assetCompositionByGroup => '按分組';

  @override
  String assetCompositionOtherCount(int count) {
    return '其他 ($count項)';
  }

  @override
  String assetCompositionGroupCount(int count) {
    return '$count 大分組';
  }

  @override
  String aiTaskHomeBannerPendingWithAnomaly(int anomalyCount) {
    return '另有 $anomalyCount 項辨識異常 · 點擊核對';
  }

  @override
  String aiTaskBadgePendingAndAnomaly(int pendingCount, int anomalyCount) {
    return '$pendingCount 待確認 · $anomalyCount 異常';
  }

  @override
  String get aiOnDeviceTestStatusPassed => '測試通過';

  @override
  String get aiOnDeviceTestStatusFailed => '測試失敗';

  @override
  String get aiOnDeviceTestInputLabel => '測試輸入';

  @override
  String get aiOnDeviceTestOutputLabel => '模型輸出';

  @override
  String aiOnDeviceTestExpectedHint(String expected) {
    return '預期：$expected';
  }

  @override
  String aiOnDeviceSpeechTestInput(String sample) {
    return '內建中文範例音訊（$sample）';
  }

  @override
  String get aiOnDeviceVisionTestImageLabel => '224×224 純色測試圖';

  @override
  String get accountReconcileLedgerLabel => '記入帳本';

  @override
  String get accountReconcileCategoryLabel => '平帳分類';

  @override
  String get accountReconcileSelectCategory => '選擇平帳分類';

  @override
  String get recordingToolbarTitle => '自訂記帳工具列';

  @override
  String get recordingToolbarHint => '拖曳調整順序，開啟開關即可常駐工具列。隱藏的工具仍可從「更多」使用。';

  @override
  String get recordingConfirmExit => '離開記帳前確認';

  @override
  String get recordingConfirmExitHint => '關閉後，返回將直接放棄未儲存的修改。';

  @override
  String get recordingUseRecentAccount => '優先使用同分類上次的帳戶';

  @override
  String get recordingUseRecentAccountHint => '在目前帳本內比對，手動選擇的帳戶優先。';

  @override
  String get recordingSwipeAccount => '上滑切換到下一個帳戶，下滑切換到上一個帳戶';

  @override
  String get recordingSwipeDay => '上滑到後一天，下滑到前一天';

  @override
  String get recordingHideTags => '隱藏記帳標籤入口';

  @override
  String get recordingMultiCurrency => '多幣別記帳';

  @override
  String get recordingMultiCurrencyDesc => '關閉時，新帳單使用帳本本位幣，已有的外幣帳單維持不變。';

  @override
  String get recordingKeypadHeight => '記帳鍵盤高度';

  @override
  String get recordingKeypadHeightReset => '還原預設值';

  @override
  String get recordingOpenOnLaunch => '開啟應用程式直接記帳';

  @override
  String get recordingOpenOnLaunchDesc => '啟動應用程式時自動進入記一筆頁面';

  @override
  String get recordingOpenOnAndroidEntryDesc => '啟動應用程式或從背景返回時，自動開啟記帳頁面';

  @override
  String get recordingRefund => '退款';

  @override
  String get recordingReimbursementReceipt => '報銷入帳';

  @override
  String get recordingReimbursementClose => '結清報銷';

  @override
  String get recordingReimbursementReopen => '重新開啟報銷';

  @override
  String get recordingUnsettled => '剩餘待結算';

  @override
  String get recordingTotalReceived => '累計入帳';

  @override
  String get recordingExcessReceived => '超額入帳';

  @override
  String get recordingDebtType => '轉帳用途';

  @override
  String get recordingDebtBorrow => '借入';

  @override
  String get recordingDebtLend => '借出';

  @override
  String get recordingDebtRepay => '償還本金';

  @override
  String get repaymentLabel => '還款';

  @override
  String get markAsRepayment => '標記為還款';

  @override
  String get markAsRepaymentHint => '轉入信用卡時預設勾選，可取消。';

  @override
  String get recordingDebtCollect => '收回本金';

  @override
  String get recordingDebtRemaining => '剩餘本金';

  @override
  String get recordingReimbursement => '報銷';

  @override
  String get reimbursementPending => '待報銷';

  @override
  String get reimbursementUnpaid => '未報銷';

  @override
  String get reimbursementPartial => '部分到帳';

  @override
  String get reimbursementClosed => '已結清';

  @override
  String get reimbursementReceipts => '到帳紀錄';

  @override
  String get reimbursementAdvance => '墊付';

  @override
  String get reimbursementOutstanding => '待收';

  @override
  String get reimbursementMonthReceived => '本月到帳';

  @override
  String get reimbursementBatchUnavailable => '請先升級雲端服務再使用批次報銷';

  @override
  String get reimbursementBatchDue => '不含本筆時待收';

  @override
  String get reimbursementBatchEdit => '批次修改';

  @override
  String get reimbursementBatchKeepAccounts => '保留各筆原帳戶';

  @override
  String get reimbursementBatchKeepTimes => '保留各筆原時間';

  @override
  String get reimbursementBatchInferred => '這些舊紀錄按帳戶和入帳時間合併。請核對每筆帳單後再儲存。';

  @override
  String get reimbursementBatchEditTitle => '修改報銷入帳';

  @override
  String get reimbursementBatchEntry => '批次報銷';

  @override
  String get reimbursementBatchHint => '請選擇同幣別的墊付帳單';

  @override
  String get reimbursementBatchAccount => '到帳帳戶';

  @override
  String get reimbursementBatchTime => '到帳時間';

  @override
  String get reimbursementBatchConfirm => '確認到帳';

  @override
  String get reimbursementBatchAmount => '本次到帳';

  @override
  String get reimbursementBatchList => '報銷清單';

  @override
  String reimbursementBatchTitle(int count) {
    return '報銷到帳（$count 筆）';
  }

  @override
  String get settlementRefundRecord => '退款紀錄';

  @override
  String get settlementReimbursementRecord => '報銷紀錄';

  @override
  String get settlementOriginal => '原帳單';

  @override
  String get settlementMissingOrigin => '原帳單無法使用';

  @override
  String get settlementFullyRefunded => '已全額退款';

  @override
  String get settlementRefunded => '已退';

  @override
  String get reimbursementOrigin => '原墊付帳單';

  @override
  String get reimbursementNoResults => '沒有符合條件的報銷紀錄';

  @override
  String get recordingTransferFee => '手續費';

  @override
  String get recordingDiscount => '優惠';

  @override
  String get recordingFeeDeducted => '從轉帳金額中扣除';

  @override
  String get recordingClearAdjustment => '清除';

  @override
  String get recordingInvalidAdjustment => '請檢查金額、手續費與優惠';

  @override
  String get transactionGesturesTitle => '帳目手勢';

  @override
  String get transactionGesturesSubtitle => '設定點按操作、左右滑動和上下切換的距離';

  @override
  String get swipeDistancesTitle => '滑動觸發距離';

  @override
  String get swipeDistanceShort => '帳單短滑';

  @override
  String get swipeDistanceLong => '帳單長滑';

  @override
  String get swipeDistanceVertical => '日期和帳戶上下滑';

  @override
  String get swipeDistancesReset => '還原預設值';

  @override
  String get transactionGestureTap => '點按';

  @override
  String get transactionGestureSwipeLeft => '左長滑';

  @override
  String get transactionGestureSwipeRight => '右長滑';

  @override
  String get transactionGestureDefault => '頁面預設';

  @override
  String get transactionGestureNone => '無操作';

  @override
  String get transactionGestureShortSwipeLeft => '左短滑';

  @override
  String get transactionGestureShortSwipeRight => '右短滑';

  @override
  String get transactionGestureExpenseOnly => '僅對支出生效';

  @override
  String get transactionGesturesHelp => '短滑、長滑可分別設定，放開時執行對應操作。刪除後可在原位撤銷，撤銷時間為 5 秒。';

  @override
  String get accountGroupsTitle => '帳戶分組';

  @override
  String get accountGroupByType => '依類型分組';

  @override
  String get accountGroupSaveFailed => '帳戶已儲存，但分組未能更新。請在編輯帳戶時重新選擇分組。';

  @override
  String get accountGroupsCustom => '自訂分組';

  @override
  String get accountGroupsDefault => '預設分組';

  @override
  String get accountGroupsNew => '新增分組';

  @override
  String get accountGroupsEdit => '編輯分組';

  @override
  String get accountGroupsName => '分組名稱';

  @override
  String get accountGroupsIcon => '分組圖示';

  @override
  String get accountGroupsMembers => '選擇帳戶';

  @override
  String get accountGroupsHint => '勾選後移入此組。取消勾選後回到預設分組，若該組已刪除則轉入「未分組」。';

  @override
  String get accountGroupsDefaultHint => '點選分組可更換圖示。刪除預設分組後，組內帳戶移到「未分組」。';

  @override
  String get accountGroupsRemove => '刪除分組';

  @override
  String get accountGroupsRemoveHint => '組內帳戶將回到各自的預設分組，若預設分組已刪除則轉入「未分組」。餘額和交易紀錄都會保留。';

  @override
  String get accountGroupsDuplicate => '分組名稱已存在';

  @override
  String get accountGroupsInvalid => '請輸入 1 至 32 個字元';

  @override
  String get accountGroupsLimit => '最多可建 100 個分組';

  @override
  String get accountGroupsNoId => '缺少帳戶識別碼，暫時無法分組或排序';

  @override
  String get accountGroupsConflict => '雲端分組已更新，本機還有未上傳的變更。請選擇要保留的版本。';

  @override
  String get accountGroupsUseLocal => '保留本機並上傳';

  @override
  String get accountGroupsUseCloud => '使用雲端分組';

  @override
  String get accountGroupsPending => '已在本機儲存，等待同步';

  @override
  String get accountGroupsStale => '分組已更新，請重新編輯。';

  @override
  String get accountGroupsFailed => '操作未完成，請重試。';

  @override
  String get v4AssetsGroupOrder => '分組排序';

  @override
  String get v4AssetsAccountOrder => '組內排序';

  @override
  String get accountGroupsUngrouped => '未分組';

  @override
  String accountGroupsRemoveDefault(String name) {
    return '刪除「$name」？';
  }

  @override
  String get accountGroupsRemoveDefaultHint => '組內帳戶會移到「未分組」。自訂分組、帳戶餘額和交易紀錄不變。之後可以恢復此分組。';

  @override
  String get accountGroupsRestoreDefaults => '恢復預設分組';

  @override
  String get accountGroupsRestoreHint => '選擇要恢復的分組。對應的未分組帳戶將自動歸回。';

  @override
  String get batchTagAppend => '追加';

  @override
  String get batchTagReplace => '取代';

  @override
  String get batchTagRemoving => '將移除以下原有標籤';

  @override
  String get batchTagChoose => '請選擇要新增或移除的標籤';

  @override
  String get searchViews => '常用篩選';

  @override
  String get searchViewName => '篩選名稱';

  @override
  String get searchMissingAttachment => '未附票據';

  @override
  String get searchRollingPeriod => '跟隨目前帳期';

  @override
  String get searchSavedViewMissing => '篩選關聯的分類、帳戶或標籤已失效';

  @override
  String get recordingLockBatch => '連續記帳固定項';

  @override
  String get recordingPinned => '已固定';

  @override
  String get recordingPinCombination => '固定分類和帳戶';

  @override
  String get recordingPairLimit => '最多固定三個組合，請先移除一個。';

  @override
  String get recordingPairSelect => '請先選擇分類和帳戶';

  @override
  String get recordingLockHint => '本輪再記時沿用，退出或切換帳本自動清除。';

  @override
  String get gestureTry => '試一試手勢';

  @override
  String get gestureSample => '測試帳單，不會修改資料';

  @override
  String get journalCompactList => '緊湊核對模式';

  @override
  String get recordingKeepLinkedKind => '為保留拆分、報銷或關聯流水，請保留目前收支類型。';

  @override
  String get settlementActualExpense => '實際支出';

  @override
  String get settlementRefundable => '剩餘可退';

  @override
  String get settlementViewOriginal => '查看原單';

  @override
  String get reimbursementTrack => '報銷跟進';

  @override
  String get reimbursementProject => '報銷專案';

  @override
  String get reimbursementParty => '經辦方';

  @override
  String get reimbursementSubmitted => '已提交';

  @override
  String get reimbursementUnsubmitted => '未提交';

  @override
  String get reimbursementOverdue => '逾期';

  @override
  String get reimbursementSubmitDate => '提交日';

  @override
  String get reimbursementExpectedDate => '預計到帳日';

  @override
  String get reimbursementPersonal => '差額轉為個人承擔';

  @override
  String get reimbursementWaiting => '等待天數';

  @override
  String get reimbursementTrackingHint => '跟進資訊僅儲存在本機，未附票據按缺少附件統計。';

  @override
  String get reimbursementNoProject => '未分專案';

  @override
  String get aiCompareExisting => '已記帳單';

  @override
  String get aiCompareDraft => '本次辨識';

  @override
  String get aiKeepBoth => '保留兩筆';

  @override
  String get aiOnlyAttach => '僅補附件';

  @override
  String get aiIgnoreDuplicate => '忽略此筆';

  @override
  String get aiCompareDuplicate => '核對疑似重複';

  @override
  String get aiSameBatch => '同批待確認';

  @override
  String get pageProbeTitle => '頁面元素探測';

  @override
  String get pageProbeSubtitle => '測試微信和支付寶的付款成功頁、帳單明細頁';

  @override
  String get pageProbeDisabled => '探測未開啟';

  @override
  String get pageProbeReady => '無障礙服務已連線';

  @override
  String get pageProbeDisconnected => '無障礙服務尚未連線，請重新整理或檢查設定';

  @override
  String get pageProbeInfo => '僅在你點按圖塊或倒數結束時探測一次。不會截圖、上傳或記帳。';

  @override
  String get pageProbeEnable => '開啟頁面探測';

  @override
  String get pageProbeConsentTitle => '允許使用無障礙服務？';

  @override
  String get pageProbeConsentBody => '此服務有讀取螢幕內容的能力。你主動觸發後，蜜蜂記帳只檢查微信或支付寶目前頁面的文字、控制項描述與結構，判斷金額、商戶、時間、付款方式和單號等欄位能否讀取。請只在付款成功頁或帳單明細頁使用。\n\n不會操作其他應用程式、截圖、記帳或上傳。最近 20 份去識別化報告儲存在本機，包含應用程式版本、探測時間、欄位類型和節點統計，不含頁面原文。你可以複製報告、清空紀錄或隨時撤回同意。';

  @override
  String get pageProbeAgree => '同意並前往設定';

  @override
  String get pageProbeSettings => '在系統無障礙設定中開啟「蜜蜂記帳 · 頁面探測」，然後返回。';

  @override
  String get pageProbeRevoke => '撤回同意';

  @override
  String get pageProbeRevokeMessage => '將停止探測、關閉服務並清空本機報告。已複製到剪貼簿的內容不受影響。';

  @override
  String get pageProbeFailed => '操作未完成，請重新整理後重試。';

  @override
  String get pageProbeUnavailable => '無法連接探測工具，請確認已安裝探測版。';

  @override
  String get pageProbeRefresh => '重新整理狀態';

  @override
  String get pageProbeTile => '快速設定圖塊';

  @override
  String get pageProbeTileHelp => '下拉並編輯快速設定，新增「頁面探測」。停在目標頁面，下拉點按圖塊後立即收起面板，稍候再回來查看報告。';

  @override
  String get pageProbeTileAdd => '新增圖塊';

  @override
  String get pageProbeTileManual => '請下拉編輯快速設定，手動新增「頁面探測」。';

  @override
  String get pageProbeTimer => '倒數探測';

  @override
  String get pageProbeTimerHelp => '先開啟目標頁面，再回來啟動倒數。結束前切回微信或支付寶，保持目標頁面可見。';

  @override
  String pageProbeSeconds(int seconds) {
    return '$seconds 秒';
  }

  @override
  String get pageProbeStart => '開始單次探測';

  @override
  String pageProbeCountdown(int seconds) {
    return '還剩 $seconds 秒，請切回目標頁面';
  }

  @override
  String get pageProbeHistory => '探測報告';

  @override
  String get pageProbeEmpty => '尚無報告。請分別測試微信和支付寶的付款成功頁、帳單明細頁。';

  @override
  String get pageProbeHistoryHelp => '僅保留最近 20 份。展開報告標註實際頁面，方便對照探測結果。';

  @override
  String get pageProbeCopyAll => '複製全部報告';

  @override
  String get pageProbeCopy => '複製去識別化報告';

  @override
  String get pageProbeClear => '清空本機的所有探測報告？';

  @override
  String get pageProbeUnknown => '未辨識';

  @override
  String get pageProbeUnlabeled => '未標註';

  @override
  String get pageProbeSuccessPage => '付款成功頁';

  @override
  String get pageProbeDetailPage => '帳單明細頁';

  @override
  String get pageProbeActual => '實際頁面';

  @override
  String get pageProbeGuess => '推測頁面';

  @override
  String get pageProbeTimedOut => '未等到目標頁面，請收起快速設定面板後重試。';

  @override
  String get pageProbeUnsupported => '未找到微信或支付寶的使用中頁面。';

  @override
  String get pageProbeLocked => '裝置已鎖定，已略過。';

  @override
  String get pageProbeBlocked => '為保護隱私，已略過此頁面。';

  @override
  String get pageProbeUnreadable => '未讀到文字或控制項描述，頁面可能受保護。';

  @override
  String pageProbeReadable(int readable, int total) {
    return '可讀節點 $readable / $total';
  }

  @override
  String pageProbeIdCount(int count) {
    return '有控制項 ID 的節點 $count 個';
  }

  @override
  String get pageProbeMerged => '合併文字';

  @override
  String get pageProbeTruncated => '已達擷取上限，結果可能不完整。';

  @override
  String get pageProbeCandidates => '欄位候選數量僅供判斷可讀性，不代表內容正確。';

  @override
  String get pageProbePaymentStatus => '付款狀態';

  @override
  String get pageProbePaid => '實付金額';

  @override
  String get pageProbeAmount => '其他金額';

  @override
  String get pageProbeDiscount => '優惠';

  @override
  String get pageProbeBalance => '餘額';

  @override
  String get pageProbeOriginal => '原價';

  @override
  String get pageProbeChannel => '付款方式';

  @override
  String get pageProbeMerchant => '商戶';

  @override
  String get pageProbeTime => '交易時間';

  @override
  String get pageProbeOrder => '完整單號';

  @override
  String get pageProbeMaskedOrder => '遮罩單號';

  @override
  String get pageRulesTitle => '頁面規則記帳';

  @override
  String get pageRulesSubtitle => '新增付款頁面，設定欄位和入帳方式';

  @override
  String get pageRuleReviewWarning => '請核對金額、付款方式和時間';

  @override
  String get pageRuleTimeWarning => '交易時間未核實';

  @override
  String get pageRuleUndo => '撤銷入帳';

  @override
  String get pageRuleUndoFailed => '帳單已修改或無法撤銷，請查看明細';

  @override
  String get pageRuleUndoQuestion => '撤銷這筆自動記帳？這筆帳單將從帳本中移除。';

  @override
  String get pageRulesEnable => '啟用頁面規則記帳';

  @override
  String get pageRulesOff => '規則已暫停，已儲存的設定會保留。';

  @override
  String get pageRulesOn => '僅檢查已開啟規則對應的應用程式。';

  @override
  String get pageRulesDefault => '預設處理方式';

  @override
  String get pageRulesNotify => '通知確認';

  @override
  String get pageRulesNotifyHint => '收到通知後可確認、編輯或略過。滑掉通知仍保留待確認帳單。';

  @override
  String get pageRulesSilent => '靜默待確認';

  @override
  String get pageRulesSilentHint => '不傳送通知，稍後在工作中心核對。';

  @override
  String get pageRulesPopup => '彈窗確認';

  @override
  String get pageRulesPopupHint => '在付款結束後顯示記帳卡片。關閉卡片後可稍後核對。';

  @override
  String get pageRulesAuto => '自動記帳';

  @override
  String get pageRulesAutoHint => '只自動記錄資訊完整、帳戶相符且未重複的新付款。其他帳單須核對。';

  @override
  String get pageRulesInherit => '跟隨全域設定';

  @override
  String get pageRulesBookedNotify => '自動記帳成功通知';

  @override
  String get pageRulesPrivate => '鎖定畫面隱藏金額及商戶';

  @override
  String get pageRulesNotifications => '開啟通知';

  @override
  String get pageRulesNoNotifications => '通知未開啟。未收到提醒時，請到工作中心核對。';

  @override
  String get pageRulesPrefs => '記帳偏好';

  @override
  String get pageRulesList => '頁面規則';

  @override
  String get pageRulesAdd => '新增頁面規則';

  @override
  String get pageRulesEdit => '編輯頁面規則';

  @override
  String get pageRulesName => '規則名稱';

  @override
  String get pageRulesActive => '啟用這條規則';

  @override
  String get pageRulesEmpty => '先新增一張微信或支付寶收據，選擇實付金額、商戶等欄位。';

  @override
  String get pageRulesDelete => '刪除規則';

  @override
  String get pageRulesDeleteHint => '刪除後將停止辨識此頁面，已有帳單和待確認紀錄會保留。';

  @override
  String get pageRulesHistory => '頁面記帳紀錄';

  @override
  String get pageRulesHistoryHint => '核對待確認帳單、查看紀錄或撤銷自動入帳';

  @override
  String get pageRulesNoHistory => '尚無頁面記帳紀錄。';

  @override
  String get pageRulesReview => '待確認與歷史';

  @override
  String get pageRulesTaskCenter => '記帳工作中心';

  @override
  String get pageRulesUndone => '已撤銷';

  @override
  String get pageRulesIgnored => '已略過';

  @override
  String get pageRulesConfirm => '確認記帳';

  @override
  String get pageRulesIgnore => '略過';

  @override
  String get pageRulesSource => '目標頁面';

  @override
  String get pageRulesCapture => '擷取頁面樣本';

  @override
  String get pageRulesCaptureHint => '開啟一張收據，再回來開始倒數。結束前切回收據，稍候後返回此頁。擷取時不會記帳。';

  @override
  String get pageRulesCaptureFailed => '未擷取到相符的收據，請核對應用程式和頁面後重試。';

  @override
  String get pageRulesBindings => '欄位對應關係';

  @override
  String get pageRulesBindingsHint => '點按欄位選擇頁面元素。顯示的樣本僅用於預覽，每次記帳都會讀取新值。';

  @override
  String get pageRulesPreview => '試算預覽';

  @override
  String get pageRulesDestination => '記入帳本';

  @override
  String get pageRulesAction => '處理方式';

  @override
  String get pageRulesUnbound => '不讀取';

  @override
  String get pageRulesChoose => '請選擇';

  @override
  String get pageRulesNoOptions => '沒有可用選項，請先在應用程式中新增。';

  @override
  String get pageRulesCheckAgain => '換一張收據再測試';

  @override
  String get pageRulesGlobalReview => '智慧記帳已開啟「入帳前確認」，自動入帳將改為待確認。';

  @override
  String get pageRulesInvalid => '請先擷取頁面並檢查必填欄位、帳本和分類。';

  @override
  String get pageRulesChanged => '帳本或規則已變更，請重新整理後重試。';

  @override
  String get pageRulesDetailsHint => '明細頁僅供核對。全域自動記帳在此頁使用通知確認，舊收據不會新增支出。';

  @override
  String get pageRulesTile => '頁面記帳';

  @override
  String get pageRulesConsent => '允許頁面規則讀取付款收據？';

  @override
  String get pageRulesDisclosure => '無障礙服務有讀取螢幕內容的能力。擷取樣本和執行已啟用的規則時，蜜蜂記帳會在本機檢查微信或支付寶目前頁面的文字、描述和結構，不截圖或模擬點擊。\n\n樣本僅在記憶體中保留 5 分鐘。規則會儲存所選欄位位置、付款方式和帳戶對應，使用交易識別碼摘要去重。符合的結果依設定產生草稿或寫入帳本，正式帳單遵循帳本的同步設定。可隨時暫停或撤回同意。';

  @override
  String get pageRulesPermission => '啟用無障礙服務';

  @override
  String get pageRulesPermissionHint => '在系統無障礙設定中開啟蜜蜂記帳的服務，然後返回此頁。';

  @override
  String get pageRulesRevoke => '撤回規則授權';

  @override
  String get pageRulesRevokeMessage => '將停用並刪除所有頁面規則，已有帳單和待確認紀錄會保留。';

  @override
  String get pageRulesTileHint => '也可以在下拉面板新增「頁面記帳」圖塊，錄製時點按並立即收起面板。';

  @override
  String get pageRulesArmTile => '用圖塊擷取';

  @override
  String get pageRulesWaiting => '請在 2 分鐘內開啟收據並點按「頁面記帳」圖塊。';

  @override
  String get pageRulesWaitingTimer => '請切回收據，擷取完成後再返回。';

  @override
  String get pageRulesMissing => '需要重新選擇';

  @override
  String get pageRulesBound => '已綁定，擷取後可調整';

  @override
  String get pageRulesNoCandidate => '沒有可用元素';

  @override
  String get pageRulesKeyword => '僅比對商戶關鍵字（選填）';

  @override
  String get pageRulesNotVerified => '需要複測';

  @override
  String get pageRulesVerified => '複測通過';

  @override
  String get pageRulesVerifyHint => '請再擷取一筆不同的付款，使用相同頁面和付款方式。兩筆都通過檢查後才可自動入帳。';

  @override
  String get pageRulesSameSample => '這是同一筆付款，請換一張收據。';

  @override
  String get pageRulesAccountHint => '請將樣本中的付款方式對應至帳戶。付款方式變更時須手動核對。';

  @override
  String get pageRulesNoAccount => '不關聯帳戶，保留待確認';

  @override
  String get pageRulesReviewOnly => '目前條件僅支援待確認';

  @override
  String get pageRulesAutoBlocked => '未複測的規則仍會保留待確認。';

  @override
  String get pageRulesWaitingEnable => '規則已儲存。請開啟頁面規則記帳後使用。';

  @override
  String get pageRulesConflict => '多條規則或帳單資訊衝突，請核對。';

  @override
  String get pageRulesAmbiguous => '符合的結果不唯一，請重新標記元素。';

  @override
  String get pageRulesStructure => '頁面結構已變更，請重新擷取。';

  @override
  String get pageRulesCurrency => '目前僅支援人民幣收據和帳本。';

  @override
  String get pageRulesAmountIssue => '未找到唯一實付金額，請重新選擇。';

  @override
  String get pageRulesIssue => '最近一次提醒';

  @override
  String get pageRulesNoMatch => '樣本與規則不符，請檢查欄位和商戶關鍵字。';

  @override
  String get pageRulesLedgerEmpty => '請先建立人民幣帳本，並新增支出分類。';

  @override
  String get pageRulesDiscard => '放棄本次修改？';

  @override
  String get pageRulesDiscardHint => '尚未儲存的規則修改和收據樣本將清除。';

  @override
  String get pageRulesResult => '已記帳';

  @override
  String get pageRulesProbeNotice => '單次探測與頁面規則分別授權。撤回單次探測會清空報告，已啟用的記帳規則仍可執行。';

  @override
  String get recurringMode => '執行方式';

  @override
  String get recurringAuto => '自動入帳';

  @override
  String get recurringConfirm => '確認後入帳';

  @override
  String get recurringRemind => '僅提醒';

  @override
  String get recurringAutoHint => '到期後自動記入帳本。';

  @override
  String get recurringConfirmHint => '到期後在首頁確認，可單獨修改本次金額。';

  @override
  String get recurringRemindHint => '到期後提醒你，不產生帳目，也不佔用預算。';

  @override
  String get recurringLead => '提前提醒';

  @override
  String get recurringLeadOff => '不提前提醒';

  @override
  String recurringLeadDays(int days) {
    return '提前 $days 天';
  }

  @override
  String get recurringLeadCustom => '自訂天數';

  @override
  String get recurringLeadToday => '到期當天';

  @override
  String get recurringNotifyAfter => '入帳後通知';

  @override
  String get recurringPosted => '已入帳';

  @override
  String get recurringDue => '已到期';

  @override
  String get recurringUpcoming => '即將到期';

  @override
  String get recurringAwaiting => '待確認';

  @override
  String get recurringSkip => '跳過本期';

  @override
  String get recurringSkipQuestion => '本期不會入帳，下一期仍按原計畫執行。';

  @override
  String get recurringPost => '確認入帳';

  @override
  String get recurringOnceAmount => '本次金額';

  @override
  String get recurringAmountHint => '僅修改本期金額，後續仍按原規則執行。';

  @override
  String get recurringOfflineAction => '連線後可處理雲端帳單';

  @override
  String get recurringActionFailed => '本期未處理，請重新整理並檢查帳戶或規則。';

  @override
  String get recurringReview => '檢視待辦';

  @override
  String get recurringNextDates => '接下來的到期日';

  @override
  String get recurringFeatureUpgrade => '升級 BeeCount Cloud 後可設定執行方式和提醒。';

  @override
  String get recurringAlertDenied => '系統通知未開啟，仍可在首頁檢視提醒。';

  @override
  String get recurringAlertDue => '有週期帳單到期，請開啟應用程式檢視。';

  @override
  String get recurringAlertSoon => '有週期帳單即將到期。';

  @override
  String get recurringAlertPosted => '週期帳單已入帳，請開啟應用程式檢視。';
}
