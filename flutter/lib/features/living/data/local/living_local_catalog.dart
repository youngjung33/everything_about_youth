import '../../domain/living_guide.dart';

/// Next curated catalog 를 서버 없이 보여 주기 위한 기기 사본.
class LivingLocalEntry {
  const LivingLocalEntry({
    required this.slug,
    required this.title,
    required this.organization,
    required this.procedureTypeId,
    required this.categoryLabel,
    required this.tags,
    required this.summary,
    required this.steps,
    this.url,
    this.regions = const [],
  });

  final String slug; // slug
  final String title; // title
  final String organization; // organization
  final String procedureTypeId; // procedureTypeId
  final String categoryLabel; // categoryLabel
  final List<String> tags; // tags
  final String summary; // summary
  final String? url; // url
  final List<Region> regions; // regions
  final List<ChecklistStep> steps; // steps

  String get id => 'local_living_$slug';
}

const _moveInUrl = 'https://www.gov.kr/mw/AA020InfoCappView.do?CappBizCD=13100000016';
const _fixedDateUrl = 'https://www.gov.kr/main?CappBizCD=30500000005&a=AA020InfoSidoCappViewApp';
const _copyUrl = 'https://www.gov.kr/mw/AA020InfoCappView.do?CappBizCD=13100000015';
const _irosUrl = 'https://www.iros.go.kr/index.jsp';
const _postalUrl = 'https://service.epost.go.kr/front.RetrieveAddressMoveInfo.postal';
const _seoulWasteUrl = 'https://news.seoul.go.kr/env/archives/564022';

const livingLocalCatalog = <LivingLocalEntry>[
  LivingLocalEntry(
    slug: 'move-in-report',
    title: '전입신고 (주민등록)',
    organization: '행정안전부·주민센터',
    procedureTypeId: 'move_in',
    categoryLabel: '전입·전출',
    tags: ['전입', '주민센터', '정부24'],
    summary: '새 거주지로 옮긴 뒤 14일 이내 전입신고를 해야 합니다. 입주한 날 전입신고와 확정일자를 함께 받아 두면 보증금 보호에 유리합니다. 관할 주민센터 또는 정부24에서 신청할 수 있습니다.',
    url: _moveInUrl,
    steps: [
      ChecklistStep(order: 1, title: '입주 전: 계약서·등기 확인', summary: '잔금 전에 계약서 특약과 등기부등본의 권리 변동을 다시 확인합니다.', url: _irosUrl),
      ChecklistStep(order: 2, title: '전입신고 서류 준비', summary: '방문 신고는 신분증, 온라인 신고는 인증 수단을 준비합니다. 다른 사람의 세대에 합가하면 그 세대주의 확인이 필요합니다.', url: _moveInUrl),
      ChecklistStep(order: 3, title: '주민센터 또는 정부24 신청', summary: '새 거주지 관할 주민센터 방문 또는 정부24 온라인 전입신고를 이용합니다.', url: _moveInUrl),
    ],
  ),
  LivingLocalEntry(
    slug: 'lease-fixed-date',
    title: '임대차 계약 확정일자',
    organization: '국토교통부·주민센터',
    procedureTypeId: 'lease',
    categoryLabel: '임대차·확정일자',
    tags: ['확정일자', '전세', '월세'],
    summary: '입주와 전입신고를 마치면 다음 날부터 대항력이 생기고, 여기에 확정일자까지 갖추면 우선변제권이 생깁니다. 주민센터 또는 등기소에서 받을 수 있으며, 계약 금액·기간과 계약서 내용이 일치해야 합니다.',
    url: _fixedDateUrl,
    steps: [
      ChecklistStep(order: 1, title: '계약서·신분증 확인', summary: '임대인·임차인 서명·날인된 계약서와 신분증을 준비합니다.'),
      ChecklistStep(order: 2, title: '확정일자 받기', summary: '관할 주민센터 또는 등기소에서 확정일자를 받습니다(수수료·절차는 기관 안내).', url: _fixedDateUrl),
      ChecklistStep(order: 3, title: '전입신고와 날짜 정리', summary: '확정일자·전입신고·실제 입주일을 메모해 두고, 분쟁 시 증거로 보관합니다.'),
    ],
  ),
  LivingLocalEntry(
    slug: 'before-move-in',
    title: '전입 전 임대차·등기 확인',
    organization: '국토교통부',
    procedureTypeId: 'lease',
    categoryLabel: '임대차·확정일자',
    tags: ['등기부등본', '깡통전세', '특약'],
    summary: '계약 전 등기부등본·건축물대장으로 소유·근저당·가압류를 확인하고, 특약(전세보증금 반환, 수리 책임 등)을 명시합니다. 청년·1인 가구는 전세사기 예방 앱·안내를 함께 확인하세요.',
    url: _irosUrl,
    steps: [
      ChecklistStep(order: 1, title: '등기부등본·건축물대장 열람', summary: '등기부등본에서 소유자·근저당·가압류를, 건축물대장에서 위반건축물 여부와 용도를 확인합니다.', url: _irosUrl),
      ChecklistStep(order: 2, title: '계약 특약 검토', summary: '보증금 반환 조건, 수리·하자, 해지 사유를 특약에 적습니다.'),
      ChecklistStep(order: 3, title: '전세보증금 반환보증(선택)', summary: 'HUG 등 전세보증금 반환보증은 임대인 동의 없이 임차인이 가입할 수 있습니다. 계약 전에 가입 가능한 주택인지 확인합니다.', url: 'https://www.khug.or.kr/hug/web/ig/dr/igdr000001.jsp'),
    ],
  ),
  LivingLocalEntry(
    slug: 'moving-day',
    title: '이사 당일·입주 직후',
    organization: '자치단체·임대인',
    procedureTypeId: 'moving',
    categoryLabel: '이사 준비',
    tags: ['이사', '하자', '실측'],
    summary: '입주 시 실측·사진으로 하자를 기록하고, 열쇠·관리비·주차 등을 확인합니다. 이사업체·보험, 관리사무소 연락처를 정리해 두세요.',
    steps: [
      ChecklistStep(order: 1, title: '실측·하자 사진', summary: '벽·바닥·창문·설비 상태를 사진·메모로 남깁니다.'),
      ChecklistStep(order: 2, title: '열쇠·관리비·주차', summary: '관리사무소에 입주 신고, 관리비·주차 등록 방법을 확인합니다.'),
      ChecklistStep(order: 3, title: '공과금 명의(예약)', summary: '전기·가스·수도·인터넷 해지·개통 일정을 이사일 전후로 맞춥니다.'),
    ],
  ),
  LivingLocalEntry(
    slug: 'utilities-transfer',
    title: '전기·가스·수도·인터넷 명의 이전',
    organization: '한국전력·지역 가스·수도사업소',
    procedureTypeId: 'utilities',
    categoryLabel: '공과금·통신',
    tags: ['전기', '가스', '인터넷'],
    summary: '이사 전후로 사용 중지·개통 신청을 합니다. 전입신고 전에도 전기 사용 신청은 가능한 경우가 많으나, 기관별 안내를 확인하세요.',
    steps: [
      ChecklistStep(order: 1, title: '전기요금 정산·명의 변경', summary: '한전 고객센터(123)나 한전ON에서 이전 집 요금을 정산하고 새 집 명의를 변경합니다. 아파트는 관리사무소에서 처리합니다.'),
      ChecklistStep(order: 2, title: '도시가스', summary: '지역 도시가스사에 연락해 안전점검·명의 변경을 신청합니다.'),
      ChecklistStep(order: 3, title: '인터넷·TV 이전', summary: '통신사에 이전 설치 예약(희망일·주소)을 잡습니다.'),
    ],
  ),
  LivingLocalEntry(
    slug: 'jumin-registration-copy',
    title: '주민등록 등·초본 발급',
    organization: '행정안전부·주민센터',
    procedureTypeId: 'registry',
    categoryLabel: '등기·주민센터',
    tags: ['등본', '초본', '주민센터', '정부24'],
    summary: '이사 후 주소 증명이 필요할 때 등본·초본을 발급합니다. 가까운 주민센터, 정부24, 무인발급기에서 발급할 수 있습니다.',
    url: _copyUrl,
    steps: [
      ChecklistStep(order: 1, title: '발급 용도 확인', summary: '세대 구성 확인은 등본, 개인 주소 변동 이력 확인은 초본으로 정합니다.'),
      ChecklistStep(order: 2, title: '정부24·주민센터 신청', summary: '본인 인증 후 발급·수령 방법(출력·전자문서지갑·방문)을 선택합니다.', url: _copyUrl),
      ChecklistStep(order: 3, title: '전입신고·주소 일치', summary: '전입신고 후 등본 주소가 실제 거주지와 일치하는지 확인합니다.'),
    ],
  ),
  LivingLocalEntry(
    slug: 'waste-recycling',
    title: '쓰레기·재활용(종량제) 안내',
    organization: '지방자치단체',
    procedureTypeId: 'waste',
    categoryLabel: '쓰레기·재활용',
    tags: ['종량제', '재활용', '대형폐기물'],
    summary: '이사 후 거주지 관할 구·군·시 종량제 봉투 규격·배출 요일·대형폐기물 신고 방법이 다릅니다. 관할 지자체 홈페이지나 지역 민원 콜센터(120 등)로 확인하세요.',
    steps: [
      ChecklistStep(order: 1, title: '관할 지자체 확인', summary: '새 주소 기준 구·군·시 환경/청소과 안내를 찾습니다.'),
      ChecklistStep(order: 2, title: '배출 요일·분리배출', summary: '일반·재활용·음식물 분리 규칙과 배출 시간대를 확인합니다.'),
      ChecklistStep(order: 3, title: '대형폐기물·이사 잔여물', summary: '가구·매트리스 등은 대형폐기물 스티커·신고 후 배출합니다.'),
    ],
  ),
  LivingLocalEntry(
    slug: 'move-out-report',
    title: '이사 나갈 때 전출 처리 (별도 전출신고 없음)',
    organization: '행정안전부·주민센터',
    procedureTypeId: 'move_in',
    categoryLabel: '전입·전출',
    tags: ['전출', '주민센터', '정부24'],
    summary: '국내 이사에는 별도의 전출신고가 없습니다. 새 집에 전입한 날부터 14일 이내에 전입신고만 하면 이전 주소의 전출이 자동으로 처리됩니다.',
    url: _moveInUrl,
    steps: [
      ChecklistStep(order: 1, title: '전출신고가 필요 없는지 확인', summary: '이전 주소지 주민센터에 따로 신고하지 않습니다. 해외 이주는 별도 절차를 따릅니다.', url: _moveInUrl),
      ChecklistStep(order: 2, title: '이사 전 보증금 반환 확인', summary: '보증금을 돌려받기 전에 전입신고를 옮기면 대항력을 잃을 수 있으니, 받지 못했다면 임차권등기명령을 먼저 확인합니다.'),
      ChecklistStep(order: 3, title: '전입 후 14일 이내 전입신고', summary: '새 집에 전입한 날부터 14일 이내에 새 주소지 주민센터나 정부24에서 전입신고를 합니다.', url: _moveInUrl),
    ],
  ),
  LivingLocalEntry(
    slug: 'postal-relocation',
    title: '우체국 주거이전서비스 (우편물)',
    organization: '우정사업본부',
    procedureTypeId: 'other',
    categoryLabel: '기타',
    tags: ['우편', '이사', 'e-priority'],
    summary: '이전 주소로 오는 일반우편·등기우편을 새 주소로 받습니다. 전입신고 때 신청을 빠뜨렸거나 기간을 더 쓰려면 우체국 주거이전 안내에서 신청합니다.',
    url: _postalUrl,
    steps: [
      ChecklistStep(order: 1, title: '신청 기간', summary: '3개월 단위로 신청하며, 같은 권역은 최초 3개월 무료, 다른 권역은 유료입니다. 연장은 종료 전에 신청합니다.', url: _postalUrl),
      ChecklistStep(order: 2, title: '신청 방법', summary: '전입신고 때 함께 신청하거나, 전입신고를 마친 뒤 인터넷우체국·우체국 창구에서 신청합니다.', url: _postalUrl),
      ChecklistStep(order: 3, title: '민간 택배·법원 송달 별도 처리', summary: '민간 택배는 대상이 아니므로 쇼핑몰 배송지를 직접 바꿉니다. 소송 중이면 법원에 송달장소를 따로 신고합니다.'),
    ],
  ),
  LivingLocalEntry(
    slug: 'seoul-waste-guide',
    title: '서울시 종량제·대형폐기물 배출',
    organization: '서울특별시',
    procedureTypeId: 'waste',
    categoryLabel: '쓰레기·재활용',
    tags: ['서울', '종량제', '대형폐기물'],
    summary: '서울 거주 기준 종량제 봉투 규격·배출 요일·대형폐기물 인터넷 신고 방법을 안내합니다. 관할 구청 청소 담당 부서나 120 다산콜센터로 자치구별 세부를 확인하세요.',
    url: _seoulWasteUrl,
    regions: [Region(sido: '서울')],
    steps: [
      ChecklistStep(order: 1, title: '자치구 배출 안내', summary: '거주 구청 종량제 규격·요일·시간대를 확인합니다.', url: _seoulWasteUrl),
      ChecklistStep(order: 2, title: '대형폐기물 신고', summary: '서울시 대형폐기물 인터넷 신고·스티커 구매 방법을 확인합니다.', url: _seoulWasteUrl),
      ChecklistStep(order: 3, title: '이사 잔여물 정리', summary: '박스·가구는 분리·신고 후 배출합니다.'),
    ],
  ),
];
