import 'package:flutter/material.dart';
import '../theme/theme.dart';

/// Демо-данные бизнес-контура для мокапа.
///
/// В рализе эти структуры приходят с сервера (ТЗ v3, раздел 9:
/// `dimensions.dict.get`, `dimensions.tree.get`, `dimensions.report`).
/// Здесь — статичный снимок с примеров из самого ТЗ, чтобы показать форму
/// интерфейса. Числа и названия — данные, а не UI, поэтому не локализуются.
class MockProject {
  final String id;
  final String title;
  final String type; // project | branch | department
  final int depth;
  final double expense;

  const MockProject({
    required this.id,
    required this.title,
    required this.type,
    this.depth = 0,
    this.expense = 0,
  });
}

class MockContractor {
  final String id;
  final String title;
  final String type; // buyer | supplier | employee
  final double expense;
  final String phone;

  const MockContractor({
    required this.id,
    required this.title,
    required this.type,
    this.expense = 0,
    this.phone = '',
  });
}

class MockR1Row {
  final String title;
  final double income;
  final double expense;

  const MockR1Row({required this.title, required this.income, required this.expense});

  double get balance => income - expense;
}

class MockMarginRow {
  final String title;
  final double revenue;
  final double directCosts;

  const MockMarginRow({required this.title, required this.revenue, required this.directCosts});

  double get margin => revenue - directCosts;
  double get marginPct => revenue > 0 ? margin / revenue * 100 : 0;
}

class MockTeamMember {
  final String name;
  final String login;
  final String role; // owner | admin | accountant | member
  final bool active;

  const MockTeamMember({
    required this.name,
    required this.login,
    required this.role,
    this.active = true,
  });
}

/// Описание отчёта R1–R11. `demoBuilder == null` — экран показывает заглушку
/// «агрегат считает сервер», потому что API ещё нет.
class MockReport {
  final String code;
  final String titleKey;
  final String questionKey;
  final bool hasDemo;

  const MockReport({
    required this.code,
    required this.titleKey,
    required this.questionKey,
    this.hasDemo = false,
  });
}

class BusinessMockData {
  BusinessMockData._();

  static const orgName = 'ИП Иванов А.С.';
  static const orgForm = 'ИП';
  static const orgCurrency = 'RUB';
  static const tariffUntil = '31.12.2026';

  /// Проекты — дерево (ТЗ 5.3.2): родитель суммирует детей.
  static const projects = <MockProject>[
    MockProject(id: '1', title: 'Бизнес', type: 'project', expense: 210000),
    MockProject(id: '2', title: 'Точка №1', type: 'department', depth: 1, expense: 96000),
    MockProject(id: '3', title: 'Точка №2', type: 'department', depth: 1, expense: 62000),
    MockProject(id: '4', title: 'Склад', type: 'department', depth: 1, expense: 52000),
    MockProject(id: '5', title: 'Ремонт офиса', type: 'project', expense: 8000),
  ];

  static const contractors = <MockContractor>[
    MockContractor(id: '1', title: 'ООО «ОптТрейд»', type: 'supplier', expense: 120000, phone: '+7 900 000-00-01'),
    MockContractor(id: '2', title: 'Арендодатель', type: 'supplier', expense: 45000, phone: '+7 900 000-00-02'),
    MockContractor(id: '3', title: 'Петров И.С.', type: 'employee', expense: 38000, phone: '+7 900 000-00-03'),
    MockContractor(id: '4', title: 'ООО «Клиент X»', type: 'buyer', expense: 0, phone: '+7 900 000-00-04'),
  ];

  /// R1 — доходы и расходы по разрезу (пример из ТЗ 5.7).
  static const r1Project = <MockR1Row>[
    MockR1Row(title: 'Сайт клиента X', income: 250000, expense: 120000),
    MockR1Row(title: 'Техподдержка', income: 150000, expense: 98000),
    MockR1Row(title: 'Без проекта', income: 5000, expense: 2000),
  ];

  static const r1Contractor = <MockR1Row>[
    MockR1Row(title: 'ООО «Клиент X»', income: 250000, expense: 0),
    MockR1Row(title: 'ООО «ОптТрейд»', income: 0, expense: 120000),
    MockR1Row(title: 'Арендодатель', income: 0, expense: 45000),
    MockR1Row(title: 'Без контрагента', income: 5000, expense: 55000),
  ];

  /// R1 в разрезе «Подразделение» (узлы типа department из дерева проектов).
  static const r1Department = <MockR1Row>[
    MockR1Row(title: 'Точка №1', income: 165000, expense: 96000),
    MockR1Row(title: 'Точка №2', income: 120000, expense: 62000),
    MockR1Row(title: 'Склад', income: 0, expense: 52000),
    MockR1Row(title: 'Без подразделения', income: 120000, expense: 10000),
  ];

  /// R7 — маржа (пример из ТЗ 5.7).
  static const margin = <MockMarginRow>[
    MockMarginRow(title: 'Сайт клиента X', revenue: 250000, directCosts: 120000),
    MockMarginRow(title: 'Техподдержка', revenue: 150000, directCosts: 98000),
  ];

  /// R6 — план/факт по разрезу (пример из ТЗ 5.6).
  static const budgetPlanFact = <({String title, double plan, double fact})>[
    (title: 'Склад', plan: 100000, fact: 112000),
    (title: 'Точка №2', plan: 80000, fact: 62000),
  ];

  /// R6 в разрезе «Контрагент».
  static const budgetPlanFactContractor = <({String title, double plan, double fact})>[
    (title: 'ООО «ОптТрейд»', plan: 110000, fact: 120000),
    (title: 'Арендодатель', plan: 50000, fact: 45000),
    (title: 'Петров И.С.', plan: 45000, fact: 38000),
  ];

  /// R6 в разрезе «Подразделение».
  static const budgetPlanFactDepartment = <({String title, double plan, double fact})>[
    (title: 'Точка №1', plan: 100000, fact: 96000),
    (title: 'Точка №2', plan: 80000, fact: 62000),
    (title: 'Склад', plan: 100000, fact: 112000),
  ];

  /// R7 в разрезе «Контрагент».
  static const marginContractor = <MockMarginRow>[
    MockMarginRow(title: 'ООО «Клиент X»', revenue: 400000, directCosts: 165000),
    MockMarginRow(title: 'Прочие покупатели', revenue: 5000, directCosts: 0),
  ];

  /// R7 в разрезе «Подразделение».
  static const marginDepartment = <MockMarginRow>[
    MockMarginRow(title: 'Точка №1', revenue: 165000, directCosts: 96000),
    MockMarginRow(title: 'Точка №2', revenue: 120000, directCosts: 62000),
  ];

  /// R2 — доходы и расходы по статьям.
  static const r2Project = <({String title, double income, double expense})>[
    (title: 'Продажи услуг', income: 395000, expense: 0),
    (title: 'Прочие доходы', income: 10000, expense: 0),
    (title: 'Зарплата', income: 0, expense: 120000),
    (title: 'Закупка материалов', income: 0, expense: 45000),
    (title: 'Аренда', income: 0, expense: 45000),
    (title: 'Ремонт офиса', income: 0, expense: 8000),
    (title: 'Прочие расходы', income: 0, expense: 2000),
  ];

  /// R2 в разрезе «Контрагент».
  static const r2Contractor = <({String title, double income, double expense})>[
    (title: 'ООО «Клиент X»', income: 400000, expense: 0),
    (title: 'Прочие покупатели', income: 5000, expense: 0),
    (title: 'ООО «ОптТрейд»', income: 0, expense: 120000),
    (title: 'Арендодатель', income: 0, expense: 45000),
    (title: 'Сотрудники', income: 0, expense: 50000),
    (title: 'Прочие', income: 0, expense: 5000),
  ];

  /// R3 — обороты по контрагентам.
  static const r3Contractor = <({String title, double income, double expense})>[
    (title: 'ООО «Клиент X»', income: 400000, expense: 0),
    (title: 'ООО «ОптТрейд»', income: 0, expense: 120000),
    (title: 'Арендодатель', income: 0, expense: 45000),
    (title: 'Петров И.С.', income: 0, expense: 38000),
    (title: 'Прочие', income: 5000, expense: 17000),
  ];

  /// R3 в разрезе «Проект».
  static const r3Project = <({String title, double income, double expense})>[
    (title: 'Сайт клиента X', income: 250000, expense: 120000),
    (title: 'Техподдержка', income: 150000, expense: 98000),
    (title: 'Без проекта', income: 5000, expense: 2000),
  ];

  /// R3 в разрезе «Подразделение».
  static const r3Department = <({String title, double income, double expense})>[
    (title: 'Точка №1', income: 165000, expense: 96000),
    (title: 'Точка №2', income: 120000, expense: 62000),
    (title: 'Склад', income: 0, expense: 52000),
    (title: 'Без подразделения', income: 120000, expense: 10000),
  ];

  /// R4 — дебиторка и кредиторка.
  static const r4Debt = <({String title, double receivable, double payable})>[
    (title: 'ООО «Клиент X»', receivable: 180000, payable: 0),
    (title: 'ООО «ОптТрейд»', receivable: 0, payable: 95000),
    (title: 'Арендодатель', receivable: 0, payable: 45000),
    (title: 'Сотрудники', receivable: 0, payable: 60000),
  ];

  /// R5 — движение денежных средств.
  static const r5FlowProject = <({String title, double inflow, double outflow})>[
    (title: 'Оплата от клиентов', inflow: 405000, outflow: 0),
    (title: 'Закупки', inflow: 0, outflow: 120000),
    (title: 'Аренда', inflow: 0, outflow: 45000),
    (title: 'Зарплата', inflow: 0, outflow: 50000),
    (title: 'Налоги и сборы', inflow: 0, outflow: 5000),
  ];

  /// R5 в разрезе «Контрагент».
  static const r5FlowContractor = <({String title, double inflow, double outflow})>[
    (title: 'ООО «Клиент X»', inflow: 400000, outflow: 0),
    (title: 'ООО «ОптТрейд»', inflow: 0, outflow: 120000),
    (title: 'Арендодатель', inflow: 0, outflow: 45000),
    (title: 'Сотрудники', inflow: 0, outflow: 50000),
    (title: 'Налоги и сборы', inflow: 0, outflow: 5000),
    (title: 'Прочие', inflow: 5000, outflow: 5000),
  ];

  /// R5 в разрезе «Подразделение».
  static const r5FlowDepartment = <({String title, double inflow, double outflow})>[
    (title: 'Точка №1', inflow: 165000, outflow: 96000),
    (title: 'Точка №2', inflow: 120000, outflow: 62000),
    (title: 'Склад', inflow: 0, outflow: 52000),
    (title: 'Без подразделения', inflow: 120000, outflow: 10000),
  ];

  /// R8 — незавершённые работы.
  static const r8Works = <({String title, double amount, double progress})>[
    (title: 'Редизайн сайта клиента', amount: 85000, progress: 0.7),
    (title: 'Обслуживание серверов', amount: 40000, progress: 0.4),
    (title: 'Перенос базы данных', amount: 60000, progress: 0.15),
  ];

  /// R9 — склад и материалы.
  static const r9Stock = <({String title, double qty, double amount})>[
    (title: 'Стойки монтажные', qty: 120, amount: 36000),
    (title: 'Кабель силовой', qty: 850, amount: 17000),
    (title: 'Расходные материалы', qty: 40, amount: 9000),
  ];

  /// R10 — задолженность по зарплате.
  static const r10Salary = <({String title, double accrued, double paid})>[
    (title: 'Петрова М.В.', accrued: 95000, paid: 95000),
    (title: 'Сидоров К.А.', accrued: 70000, paid: 45000),
    (title: 'Кузнецов П.П.', accrued: 55000, paid: 35000),
  ];

  /// R11 — эффективность персонала.
  static const r11Staff = <({String title, double load, int projects})>[
    (title: 'Петрова М.В.', load: 0.92, projects: 4),
    (title: 'Сидоров К.А.', load: 0.68, projects: 3),
    (title: 'Кузнецов П.П.', load: 0.45, projects: 2),
  ];

  /// R12 — факт налогов за месяц (мокап: только факт, без плана).
  static const r12Taxes = <({String titleKey, double fact})>[
    (titleKey: 'business.r12.vat', fact: 81000),
    (titleKey: 'business.r12.profit_tax', fact: 41000),
    (titleKey: 'business.r12.contributions', fact: 90000),
    (titleKey: 'business.r12.other', fact: 5000),
  ];

  /// Демо-планы месяца для «Сводки бюджета» на главной: подставляются,
  /// когда у пользователя нет ни одного бюджета, чтобы карточка была не пустой.
  static const summaryPlanIncome = 405000.0;
  static const summaryPlanExpense = 220000.0;

  static const team = <MockTeamMember>[
    MockTeamMember(name: 'Иванов А.С.', login: 'ivanov', role: 'owner'),
    MockTeamMember(name: 'Петрова М.В.', login: 'buhgalter', role: 'accountant'),
    MockTeamMember(name: 'Сидоров К.А.', login: 'manager', role: 'member'),
  ];

  /// Каталог отчётов R1–R12 (ТЗ 5.7; R12 «Налоговый учёт» — только факт
  /// налогов, без фильтра по разрезу).
  static const reports = <MockReport>[
    MockReport(code: 'R1', titleKey: 'business.report.r1', questionKey: 'business.question.r1', hasDemo: true),
    MockReport(code: 'R2', titleKey: 'business.report.r2', questionKey: 'business.question.r2'),
    MockReport(code: 'R3', titleKey: 'business.report.r3', questionKey: 'business.question.r3'),
    MockReport(code: 'R4', titleKey: 'business.report.r4', questionKey: 'business.question.r4'),
    MockReport(code: 'R5', titleKey: 'business.report.r5', questionKey: 'business.question.r5'),
    MockReport(code: 'R6', titleKey: 'business.report.r6', questionKey: 'business.question.r6', hasDemo: true),
    MockReport(code: 'R7', titleKey: 'business.report.r7', questionKey: 'business.question.r7', hasDemo: true),
    MockReport(code: 'R8', titleKey: 'business.report.r8', questionKey: 'business.question.r8'),
    MockReport(code: 'R9', titleKey: 'business.report.r9', questionKey: 'business.question.r9'),
    MockReport(code: 'R10', titleKey: 'business.report.r10', questionKey: 'business.question.r10'),
    MockReport(code: 'R11', titleKey: 'business.report.r11', questionKey: 'business.question.r11'),
    MockReport(code: 'R12', titleKey: 'business.report.r12', questionKey: 'business.question.r12', hasDemo: true),
  ];

  static Color typeColor(String type) {
    switch (type) {
      case 'department':
        return AppColors.transfer;
      case 'branch':
        return AppColors.warning;
      case 'supplier':
        return AppColors.expense;
      case 'employee':
        return AppColors.warning;
      case 'buyer':
        return AppColors.success;
      default:
        return AppColors.primary;
    }
  }

  static List<MockR1Row> r1Rows(String dimension) => dimension == 'contractor'
      ? r1Contractor
      : dimension == 'department'
          ? r1Department
          : r1Project;

  /// R2 — статьи доходов/расходов; разрез подразделения для статей
  /// не меняет строки (статья не привязана к подразделению).
  static List<({String title, double income, double expense})> r2Rows(String dimension) =>
      dimension == 'contractor' ? r2Contractor : r2Project;

  static List<({String title, double income, double expense})> r3Rows(String dimension) =>
      dimension == 'contractor'
          ? r3Contractor
          : dimension == 'department'
              ? r3Department
              : r3Project;

  static List<({String title, double inflow, double outflow})> r5Rows(String dimension) =>
      dimension == 'contractor'
          ? r5FlowContractor
          : dimension == 'department'
              ? r5FlowDepartment
              : r5FlowProject;

  static List<({String title, double plan, double fact})> r6Rows(String dimension) =>
      dimension == 'contractor'
          ? budgetPlanFactContractor
          : dimension == 'department'
              ? budgetPlanFactDepartment
              : budgetPlanFact;

  static List<MockMarginRow> r7Rows(String dimension) => dimension == 'contractor'
      ? marginContractor
      : dimension == 'department'
          ? marginDepartment
          : margin;

  /// Бизнес-рекомендации главной страницы (мокап, ТЗ 5.9).
  ///
  /// В релизе их считает сервер по бизнес-показателям; здесь — снимок
  /// формулировок, чтобы показать тон и формат блока.
  static const recommendations = <({String titleKey, String descKey})>[
    (
      titleKey: 'business.rec.overrun',
      descKey: 'business.rec.overrun_desc',
    ),
    (
      titleKey: 'business.rec.margin',
      descKey: 'business.rec.margin_desc',
    ),
    (
      titleKey: 'business.rec.supplier',
      descKey: 'business.rec.supplier_desc',
    ),
    (
      titleKey: 'business.rec.tax',
      descKey: 'business.rec.tax_desc',
    ),
  ];

  /// Детерминированный множитель периода для демо-данных отчётов.
  ///
  /// Примеры из ТЗ заданы для октября, поэтому октябрь всегда даёт 1.0 и
  /// совпадает с примерами; остальные месяцы показывают правдоподобно
  /// отличающиеся цифры, чтобы фильтр периода на экране «Отчёты» был
  /// нагляден. При подключении бэкенда метод уходит вместе с мокапом.
  static double periodFactor(DateTime period) {
    if (period.month == 10) return 1.0;
    return 0.85 + ((period.month * 7 + period.year) % 30) / 100;
  }
}
