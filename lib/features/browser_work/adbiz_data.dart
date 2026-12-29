import 'package:flutter/widgets.dart';

import '../../core/localization/app_strings.dart';
import '../adbiz/domain/adbiz_models.dart';

// What the UTEP Reklam pages show and do, worked out by the classic screens and
// cards (their numbers, checks and actions are the only ones) and handed to the
// browser-scrolled page (owner, 28.12.2026 — the admins' trial).

/// "Bu ay götürdüyü" (AdbizMonthTakenCard).
class AdbTakenView {
  final String title;
  final bool atNow;
  final AdbizMonthTaken? m;
  final void Function(int by) step;

  /// Null = this viewer adds no correction.
  final VoidCallback? add;
  final void Function(AdbizTakenItem) delete;
  const AdbTakenView({required this.title, required this.atNow, required this.m, required this.step, required this.add, required this.delete});
}

/// Borclar (AdbizDebtsCard).
class AdbDebtsView {
  final List<AdbizDebt> debts;
  final Map<String, String> names;

  /// The panel's worker choice; empty = no choice shown.
  final List<({String id, String name})> workers;
  final String? worker, error;
  final bool busy;
  final TextEditingController title, amount, phone;
  final VoidCallback add;
  final void Function(AdbizDebt) delete, call, chat;
  final ValueChanged<String> pick;
  const AdbDebtsView({
    required this.debts,
    required this.names,
    required this.workers,
    required this.worker,
    required this.error,
    required this.busy,
    required this.title,
    required this.amount,
    required this.phone,
    required this.add,
    required this.delete,
    required this.call,
    required this.chat,
    required this.pick,
  });
}

/// The worker's own card (AdbizMyAccountCard).
class AdbAccountView {
  final AdbizMyKassa kassa;
  final String? photo;
  final String initials, name;
  final double? bonus;
  final double total;
  final bool uploading;
  final VoidCallback? take, changePhoto;
  final VoidCallback open;
  const AdbAccountView({
    required this.kassa,
    required this.photo,
    required this.initials,
    required this.name,
    required this.bonus,
    required this.total,
    required this.uploading,
    required this.take,
    required this.changePhoto,
    required this.open,
  });
}

/// One day of the notebook (AdbizDayPanel).
class AdbDayView {
  final AdbizDay day;
  final bool isToday, open, manager, masked, showTarget, v113, canAdd, canFix, canWorkerFix, workerReopen;
  final DayProgress p;
  final AdbizCompany? company;
  final List<String> tasks;
  final AdbizMonth? month;
  final double debt, card;
  final List<AdbizEntry> entries;
  final List<AdbizExpense> expenses;
  final TextEditingController title, amount, xTitle, xAmount;
  final bool ticked, busy, xBusy, xShown;
  final String? error, xError;
  final (String, int)? focus;
  final VoidCallback add, addExpense, showExpenses, close, reopen, deleteDay;
  final ValueChanged<bool> tick;
  final void Function(AdbizEntry) edit, workerFix, delete;
  final void Function(AdbizEntry, bool) setCard;
  final void Function(AdbizExpense) editExpense, deleteExpense;
  const AdbDayView({
    required this.day,
    required this.isToday,
    required this.open,
    required this.manager,
    required this.masked,
    required this.showTarget,
    required this.v113,
    required this.canAdd,
    required this.canFix,
    required this.canWorkerFix,
    required this.workerReopen,
    required this.p,
    required this.company,
    required this.tasks,
    required this.month,
    required this.debt,
    required this.card,
    required this.entries,
    required this.expenses,
    required this.title,
    required this.amount,
    required this.xTitle,
    required this.xAmount,
    required this.ticked,
    required this.busy,
    required this.xBusy,
    required this.xShown,
    required this.error,
    required this.xError,
    required this.focus,
    required this.add,
    required this.addExpense,
    required this.showExpenses,
    required this.close,
    required this.reopen,
    required this.deleteDay,
    required this.tick,
    required this.edit,
    required this.workerFix,
    required this.delete,
    required this.setCard,
    required this.editExpense,
    required this.deleteExpense,
  });
}

/// The day's panel with the cards that stand under it.
typedef AdbDayParts = ({AdbDayView view, AdbizMyKassa? kassa, AdbAccountView? account, AdbDebtsView debts});

/// The notebook page: [day] null = no open day (the "open" card).
class AdbNotebookData {
  final AppStrings s;
  final String lang;
  final DateTime today;
  final bool busy, manager;
  final List<AdbizDay> history;
  final VoidCallback open, otherDate;
  final ValueChanged<String> pick;
  const AdbNotebookData({
    required this.s,
    required this.lang,
    required this.today,
    required this.busy,
    required this.manager,
    required this.history,
    required this.open,
    required this.otherDate,
    required this.pick,
  });
}

/// One worker's kassa page.
class AdbKassaData {
  final AppStrings s;
  final AdbizKassaDetail d;
  final bool chief, busy;
  final AdbTakenView? taken;
  final VoidCallback? onName;
  final VoidCallback onClose, onReopen;
  final Future<void> Function() onRefresh;
  const AdbKassaData({
    required this.s,
    required this.d,
    required this.chief,
    required this.busy,
    required this.taken,
    required this.onName,
    required this.onClose,
    required this.onReopen,
    required this.onRefresh,
  });
}

/// "Mənim hesabım".
class AdbMyAccountData {
  final AppStrings s;
  final AdbizBonus b;

  /// The owner / Baş admin looks at a worker's account.
  final bool other;
  final AdbTakenView? taken;
  final Future<void> Function() onRefresh;
  const AdbMyAccountData({required this.s, required this.b, required this.other, required this.taken, required this.onRefresh});
}

/// "Reklam idarəetməsi" of the Baş admin.
class AdbAdminData {
  final AppStrings s;
  final bool loading;
  final List<AdbizCompany> companies;
  final Map<String, AdbizKassa> kassa;
  final void Function(AdbizKassaRow) onEdit, onPay, onUnpay, onBonus, onBonusRemove;
  final void Function(AdbizCompany) onDelete;
  final Future<void> Function() onRefresh;
  const AdbAdminData({
    required this.s,
    required this.loading,
    required this.companies,
    required this.kassa,
    required this.onEdit,
    required this.onPay,
    required this.onUnpay,
    required this.onBonus,
    required this.onBonusRemove,
    required this.onDelete,
    required this.onRefresh,
  });
}

/// A month / year row of the panel.
typedef AdbTile = ({int key, String title, AdbizPeriodSum sum, bool selected});

/// One company's panel.
class AdbCompanyData {
  final AppStrings s;
  final AdbizPeriod period;
  final String periodLabel, caption, minusText;
  final double net, oldNet;
  final AdbizReport? r;
  final AdbizCompany? company;
  final AdbizKassa? kassa;
  final List<AdbizExpense> expenses;
  final double? monthTarget;
  final bool chief, canStaff, v113, busy;
  final List<AdbTile> tiles;
  final double maxNet;
  final String? tilesError;

  /// "Köhnə hesab · Noyabr" and its line (the month view).
  final (String, String)? oldMonth;
  final ValueChanged<AdbizPeriod> onPeriod;
  final ValueChanged<int> onShift, onTile;
  final ValueChanged<DateTime> onDay, onDeleteDay;
  final VoidCallback onOldMonth, onAddMember, onEditCompany, onMonthTarget, onWords, onAddExpense;
  final ValueChanged<bool> onShowTarget;
  final void Function(AdbizWorkerSum) onWorker;
  final void Function(String action, AdbizWorkerSum w) onWorkerMenu;
  final List<(String, String)> Function(AdbizWorkerSum) workerMenu;
  final void Function(AdbizExpense) onEditExpense, onDeleteExpense;
  final Future<void> Function() onRefresh;
  const AdbCompanyData({
    required this.s,
    required this.period,
    required this.periodLabel,
    required this.caption,
    required this.minusText,
    required this.net,
    required this.oldNet,
    required this.r,
    required this.company,
    required this.kassa,
    required this.expenses,
    required this.monthTarget,
    required this.chief,
    required this.canStaff,
    required this.v113,
    required this.busy,
    required this.tiles,
    required this.maxNet,
    required this.tilesError,
    required this.oldMonth,
    required this.onPeriod,
    required this.onShift,
    required this.onTile,
    required this.onDay,
    required this.onDeleteDay,
    required this.onOldMonth,
    required this.onAddMember,
    required this.onEditCompany,
    required this.onMonthTarget,
    required this.onWords,
    required this.onAddExpense,
    required this.onShowTarget,
    required this.onWorker,
    required this.onWorkerMenu,
    required this.workerMenu,
    required this.onEditExpense,
    required this.onDeleteExpense,
    required this.onRefresh,
  });
}
