import { PrismaClient } from '@prisma/client';
import * as bcrypt from 'bcryptjs';

const prisma = new PrismaClient();

async function main() {
  console.log('🌊 开始初始化青橙私教种子数据...');

  // 1. 俱乐部全局配置
  await prisma.clubSetting.upsert({
    where: { id: 'default' },
    update: {},
    create: {
      id: 'default',
      clubName: '青橙游泳俱乐部',
      freeCancelHours: 6,
      autoConfirmHours: 24,
      lowBalanceThreshold: 3,
    },
  });

  // 清理旧演示数据以保证幂等可重跑
  const existingManager = await prisma.user.findUnique({ where: { phone: '13800000001' } });
  if (existingManager) {
    console.log('✅ 已检测到种子数据存在，跳过重复初始化。');
    return;
  }

  // 2. 创建两个泳馆校区
  const venueOlympic = await prisma.venue.create({
    data: {
      name: '青橙奥体中心恒温泳馆',
      address: '奥体东路88号游泳跳水馆1层',
      phone: '020-88886601',
      openTime: '09:00',
      closeTime: '21:30',
      laneCount: 8,
      notes: '50米标准国标池，水温恒定27.5℃，适合长训与进阶教学',
    },
  });

  const venueSunny = await prisma.venue.create({
    data: {
      name: '青橙星河湾少儿阳光馆',
      address: '星河大道166号商业广场3楼',
      phone: '020-88886602',
      openTime: '09:30',
      closeTime: '21:00',
      laneCount: 6,
      notes: '25米半标浅水教学池（水深0.9m-1.3m），水温30℃，适合少儿启蒙',
    },
  });

  // 3. 创建账号：馆长兼教练、专职教练A、专职教练B、二胎家长
  const pwdHash = await bcrypt.hash('123456', 10);

  const managerUser = await prisma.user.create({
    data: {
      phone: '13800000001',
      passwordHash: pwdHash,
      name: '林馆长',
      roles: 'MANAGER,COACH',
      avatarColor: '#00838F',
      coachProfile: {
        create: {
          title: '总教练 / 俱乐部创始人',
          specialties: '四式技术精修,竞技转身出发,中考体育冲刺',
          certificates: '国家健将级运动员,中级游泳教练员,高级救生员',
          bio: '12年青少年泳队执教经验，累计培养市级达标队员200+人',
          defaultVenueId: venueOlympic.id,
        },
      },
    },
  });

  const coachChen = await prisma.user.create({
    data: {
      phone: '13800000002',
      passwordHash: pwdHash,
      name: '陈晓宇教练',
      roles: 'COACH',
      avatarColor: '#FF7043',
      coachProfile: {
        create: {
          title: '少儿启蒙金牌教练',
          specialties: '零基础恐水克服,蛙泳,自由泳',
          certificates: '国家一级社会体育指导员,五级游泳救生员',
          bio: '耐心亲和，擅长引导4-10岁小朋友在快乐中掌握规范蛙自泳姿',
          defaultVenueId: venueSunny.id,
        },
      },
    },
  });

  const coachZhou = await prisma.user.create({
    data: {
      phone: '13800000003',
      passwordHash: pwdHash,
      name: '周凯教练',
      roles: 'COACH',
      avatarColor: '#26A69A',
      coachProfile: {
        create: {
          title: '青少儿长训主教练',
          specialties: '蝶泳,仰泳,青少儿长训体能与配速',
          certificates: '国家一级运动员,高级社会体育指导员',
          bio: '省队退役队员，专注青少年四式衔接与耐力专项突破',
          defaultVenueId: venueOlympic.id,
        },
      },
    },
  });

  const parentZhang = await prisma.user.create({
    data: {
      phone: '13900000001',
      passwordHash: pwdHash,
      name: '张妈妈',
      roles: 'PARENT',
      avatarColor: '#5C6BC0',
    },
  });

  // 4. 创建四式泳姿技能树（6大阶段，22个核心技能节点）
  const skillTreeData = [
    {
      name: '熟悉水性',
      code: 'WATER_FAMILIARITY',
      colorHex: '#29B6F6',
      sortOrder: 1,
      nodes: [
        { name: '水中憋气吐泡泡15秒', description: '面部浸入水中，口鼻交替平稳呼气不少于15秒' },
        { name: '展体漂浮与独立站立', description: '俯卧放松漂浮5秒后屈膝收腿平稳站立' },
        { name: '流线型蹬壁滑行5米', description: '双臂夹耳叠手，蹬池壁保持流线型滑行达5米' },
      ],
    },
    {
      name: '蛙泳体系',
      code: 'BREASTSTROKE',
      colorHex: '#26A69A',
      sortOrder: 2,
      nodes: [
        { name: '蛙泳收翻蹬夹腿部动作', description: '持板完成标准翻脚掌、外蹬内夹并拢滑行15米' },
        { name: '蛙泳外划内抱抬头换气', description: '早吸气、低头伸臂时机准确，不耸肩不下沉' },
        { name: '蛙泳手腿呼吸完整配合15米', description: '遵循“划手换气-伸手低头-收腿蹬夹-滑行”节奏游进15米' },
        { name: '蛙泳连续标准游进50米', description: '不踩底不扒水线，动作舒展连贯完成50米考核' },
      ],
    },
    {
      name: '自由泳体系',
      code: 'FREESTYLE',
      colorHex: '#0097A7',
      sortOrder: 3,
      nodes: [
        { name: '自由泳大腿带动鞭状打水25米', description: '踝关节放松内扣，持板连续打水25米水花均匀' },
        { name: '高肘抱水推水与侧向转头换气', description: '身体绕纵轴滚动，贴水面侧转头吸气不抬头' },
        { name: '自由泳6次腿2次手完整配合25米', description: '打腿与移臂节奏稳定，身体位置平直游进25米' },
        { name: '自由泳50米速度达标测验', description: '全程保持高肘抓水与节奏呼吸完成50米计时测验' },
      ],
    },
    {
      name: '仰泳体系',
      code: 'BACKSTROKE',
      colorHex: '#42A5F5',
      sortOrder: 4,
      nodes: [
        { name: '仰卧平浮挺髋反打腿25米', description: '耳朵入水、下巴微收、髋部贴近水面连续反打腿' },
        { name: '仰泳直臂移臂小指入水划水', description: '大拇指领先出水、转肩小指入水完成双臂衔接' },
        { name: '仰泳完整配合50米直线游进', description: '利用泳池顶棚参照线保持方向不偏航完成50米' },
      ],
    },
    {
      name: '蝶泳体系',
      code: 'BUTTERFLY',
      colorHex: '#FF7043',
      sortOrder: 5,
      nodes: [
        { name: '躯干发力海豚式波浪打腿15米', description: '胸腰髋连贯传导发力，双腿并拢鞭打水下推进' },
        { name: '蝶泳双臂外划抱水移臂呼吸', description: '推水末期顺势低平下巴前伸换气，双臂贴水面移臂' },
        { name: '蝶泳两次腿一次手配合25米', description: '手入水打第一次腿、推水出水打第二次腿连贯游完25米' },
      ],
    },
    {
      name: '出发转身与自救',
      code: 'STARTS_TURNS',
      colorHex: '#AB47BC',
      sortOrder: 6,
      nodes: [
        { name: '深水区立泳踩水30秒', description: '双手摸水配合蛙泳交替蹬夹腿，头部稳定露出水面30秒' },
        { name: '出发台/池边抓台跳水入水', description: '入水点集中，水下衔接海豚腿滑行至10米出水' },
        { name: '蛙泳/蝶泳双手触壁转身', description: '双手同时触壁、团身收腿侧倒蹬离池壁呈流线型' },
        { name: '自由泳前滚翻触壁转身', description: '不触壁前滚翻团身，双脚蹬壁侧转体衔接水下打腿' },
      ],
    },
  ];

  const allNodes: { id: string; name: string; code: string }[] = [];
  for (const cat of skillTreeData) {
    const createdCat = await prisma.skillCategory.create({
      data: {
        name: cat.name,
        code: cat.code,
        colorHex: cat.colorHex,
        sortOrder: cat.sortOrder,
      },
    });
    for (let i = 0; i < cat.nodes.length; i++) {
      const node = await prisma.skillNode.create({
        data: {
          categoryId: createdCat.id,
          name: cat.nodes[i].name,
          description: cat.nodes[i].description,
          sortOrder: i + 1,
        },
      });
      allNodes.push({ id: node.id, name: node.name, code: cat.code });
    }
  }

  // 5. 创建课包模板
  const tpl1v1Beginner = await prisma.courseTemplate.create({
    data: {
      name: '1对1少儿蛙自启蒙私教包(10节)',
      classType: 'ONE_ON_ONE',
      totalLessons: 10,
      referencePrice: 2600,
      maxStudents: 1,
      validityDays: 180,
      defaultCoachFee: 110,
      description: '零基础1对1专属定制，包学会标准蛙泳25米及熟悉自由泳基础',
    },
  });

  const tpl1v1Pro = await prisma.courseTemplate.create({
    data: {
      name: '1对1四式技术精修包(20节)',
      classType: 'ONE_ON_ONE',
      totalLessons: 20,
      referencePrice: 4800,
      maxStudents: 1,
      validityDays: 365,
      defaultCoachFee: 120,
      description: '针对有基础学员，精雕高肘抱水、换气阻力控制及转身细节',
    },
  });

  const tplSmallGroup = await prisma.courseTemplate.create({
    data: {
      name: '1对3蛙泳提高小班包(15节)',
      classType: 'SMALL_GROUP',
      totalLessons: 15,
      referencePrice: 1950,
      maxStudents: 3,
      validityDays: 180,
      defaultCoachFee: 55,
      description: '同水平3人精致小班，同伴激励氛围好，按次消课',
    },
  });

  const tplLongTerm = await prisma.courseTemplate.create({
    data: {
      name: '青少儿长训竞速卡(30节)',
      classType: 'LONG_TERM',
      totalLessons: 30,
      referencePrice: 2700,
      maxStudents: 12,
      validityDays: 240,
      defaultCoachFee: 35,
      description: '俱乐部常训梯队，每次90分钟有氧耐力+专项冲刺测验',
    },
  });

  // 为林馆长配置专属高阶课时费
  await prisma.coachFeeOverride.create({
    data: {
      coachId: managerUser.id,
      templateId: tpl1v1Pro.id,
      feePerLesson: 150,
    },
  });

  // 6. 创建学员档案：二胎家庭(张乐乐、张果果) + 待认领家庭(王浩然)
  const studentLele = await prisma.student.create({
    data: {
      name: '张乐乐',
      gender: 'M',
      birthDate: '2018-05-12',
      levelTag: '蛙泳进阶',
      healthNotes: '轻微鼻炎，下水前需提醒佩戴鼻夹或做好热身',
      guardianPhone: '13900000001',
      guardianName: '张妈妈',
      guardianId: parentZhang.id,
    },
  });

  const studentGuoguo = await prisma.student.create({
    data: {
      name: '张果果',
      gender: 'F',
      birthDate: '2015-09-03',
      levelTag: '四式长训队',
      healthNotes: '体能充沛，目标备战区青少年锦标赛50m自由泳',
      guardianPhone: '13900000001',
      guardianName: '张妈妈',
      guardianId: parentZhang.id,
    },
  });

  const studentHaoran = await prisma.student.create({
    data: {
      name: '王浩然',
      gender: 'M',
      birthDate: '2019-07-20',
      levelTag: '零基础',
      healthNotes: '首次接触泳池，怕水需耐心鼓励',
      guardianPhone: '13900000002',
      guardianName: '王爸爸',
      guardianId: null, // 演示自动认领：王爸爸使用 13900000002 首次登录时自动绑定！
    },
  });

  // 7. 创建课时包与审计流水
  const now = new Date();
  const sixMonthsLater = new Date(now.getTime() + 180 * 24 * 3600 * 1000);

  // 乐乐的 1对1 课包（剩 2 节可用：总10，已消7，待确认1 -> 触发续费预警演示！）
  const pkgLele1v1 = await prisma.enrollmentPackage.create({
    data: {
      studentId: studentLele.id,
      templateId: tpl1v1Beginner.id,
      classType: 'ONE_ON_ONE',
      venueId: venueSunny.id,
      primaryCoachId: coachChen.id,
      totalLessons: 10,
      consumedLessons: 7,
      pendingConfirmLessons: 1,
      paidAmount: 2600,
      paymentNote: '门店微信收款（收据号#20261008）',
      approvalStatus: 'APPROVED',
      status: 'ACTIVE',
      createdById: managerUser.id,
      approvedById: managerUser.id,
      approvedAt: now,
      expiresAt: sixMonthsLater,
      lowBalanceAlerted: true,
      auditLogs: {
        create: {
          action: 'APPROVE_OPEN',
          deltaLessons: 10,
          amountDelta: 2600,
          operatorId: managerUser.id,
          remark: '馆长直接录入开通10节少儿启蒙1对1课包',
        },
      },
    },
  });

  // 果果的长训课包（总30，已消8）
  const pkgGuoguoLong = await prisma.enrollmentPackage.create({
    data: {
      studentId: studentGuoguo.id,
      templateId: tplLongTerm.id,
      classType: 'LONG_TERM',
      venueId: venueOlympic.id,
      primaryCoachId: coachZhou.id,
      totalLessons: 30,
      consumedLessons: 8,
      pendingConfirmLessons: 0,
      paidAmount: 2700,
      paymentNote: '门店支付宝转账',
      approvalStatus: 'APPROVED',
      status: 'ACTIVE',
      createdById: managerUser.id,
      approvedById: managerUser.id,
      approvedAt: now,
      expiresAt: sixMonthsLater,
      auditLogs: {
        create: {
          action: 'APPROVE_OPEN',
          deltaLessons: 30,
          amountDelta: 2700,
          operatorId: managerUser.id,
          remark: '长训竞速班30节课包开通',
        },
      },
    },
  });

  // 王浩然（待认领）的1对1课包
  await prisma.enrollmentPackage.create({
    data: {
      studentId: studentHaoran.id,
      templateId: tpl1v1Beginner.id,
      classType: 'ONE_ON_ONE',
      venueId: venueSunny.id,
      primaryCoachId: coachChen.id,
      totalLessons: 10,
      consumedLessons: 0,
      pendingConfirmLessons: 0,
      paidAmount: 2600,
      paymentNote: '前台现金刷卡',
      approvalStatus: 'APPROVED',
      status: 'ACTIVE',
      createdById: managerUser.id,
      approvedById: managerUser.id,
      approvedAt: now,
      expiresAt: sixMonthsLater,
    },
  });

  // 陈教练刚刚提交的一笔【待馆长审批】续费课包申请（供馆长端一键审批演示）
  await prisma.enrollmentPackage.create({
    data: {
      studentId: studentLele.id,
      templateId: tplSmallGroup.id,
      classType: 'SMALL_GROUP',
      venueId: venueSunny.id,
      primaryCoachId: coachChen.id,
      totalLessons: 15,
      consumedLessons: 0,
      pendingConfirmLessons: 0,
      paidAmount: 1880,
      paymentNote: '老学员续报1对3小班优惠价，家长已微信转给前台核收',
      approvalStatus: 'PENDING_APPROVAL',
      status: 'ACTIVE',
      createdById: coachChen.id,
      expiresAt: sixMonthsLater,
      auditLogs: {
        create: {
          action: 'CREATE_APPLY',
          deltaLessons: 15,
          amountDelta: 1880,
          operatorId: coachChen.id,
          remark: '陈教练提交续课录单申请，等待林馆长审批',
        },
      },
    },
  });

  // 8. 点亮乐乐与果果的泳姿技能树进度
  for (const n of allNodes) {
    if (n.code === 'WATER_FAMILIARITY') {
      await prisma.studentSkillProgress.create({
        data: { studentId: studentLele.id, skillNodeId: n.id, status: 'MASTERED', updatedById: coachChen.id },
      });
      await prisma.studentSkillProgress.create({
        data: { studentId: studentGuoguo.id, skillNodeId: n.id, status: 'MASTERED', updatedById: coachZhou.id },
      });
    } else if (n.code === 'BREASTSTROKE') {
      const leleStatus = n.name.includes('50米') ? 'PRACTICING' : 'MASTERED';
      await prisma.studentSkillProgress.create({
        data: { studentId: studentLele.id, skillNodeId: n.id, status: leleStatus, updatedById: coachChen.id },
      });
      await prisma.studentSkillProgress.create({
        data: { studentId: studentGuoguo.id, skillNodeId: n.id, status: 'MASTERED', updatedById: coachZhou.id },
      });
    } else if (n.code === 'FREESTYLE') {
      await prisma.studentSkillProgress.create({
        data: { studentId: studentGuoguo.id, skillNodeId: n.id, status: 'MASTERED', updatedById: coachZhou.id },
      });
    } else if (n.code === 'BACKSTROKE' || n.code === 'BUTTERFLY') {
      await prisma.studentSkillProgress.create({
        data: { studentId: studentGuoguo.id, skillNodeId: n.id, status: 'PRACTICING', updatedById: coachZhou.id },
      });
    }
  }

  // 9. 创建固定长训班并生成未来排课
  const fixedLongClass = await prisma.fixedClass.create({
    data: {
      name: '青少儿长训竞速A队（周三/周六晚）',
      classType: 'LONG_TERM',
      venueId: venueOlympic.id,
      coachId: coachZhou.id,
      maxCapacity: 12,
      scheduleRuleDesc: '每周三、周六 18:30 - 20:00（奥体50m深水池第7泳道）',
      members: {
        create: {
          studentId: studentGuoguo.id,
          packageId: pkgGuoguoLong.id,
        },
      },
    },
  });

  // 10. 创建历史课次 + 秒表成绩折线数据 + 待家长确认课次 + 未来可约时段
  const dayMs = 24 * 3600 * 1000;
  const baseDay = new Date(now.getFullYear(), now.getMonth(), now.getDate());

  // 果果的4次历史50m自由泳成绩（展示明显的进步曲线: 46.8s -> 44.5s -> 42.9s -> 41.2s）
  const guoguoHistory = [
    { daysAgo: 21, dist: 1600, sec: 46.8, comment: '转身蹬壁略慢，后程打腿频率需保持' },
    { daysAgo: 14, dist: 1800, sec: 44.5, comment: '高肘抱水质量明显提升，划频稳定' },
    { daysAgo: 7, dist: 2000, sec: 42.9, comment: '前25米冲刺果断，滚翻转身衔接顺畅' },
    { daysAgo: 3, dist: 2200, sec: 41.2, comment: '突破42秒大关！水下海豚腿出水节奏极佳' },
  ];

  for (const item of guoguoHistory) {
    const start = new Date(baseDay.getTime() - item.daysAgo * dayMs + 18.5 * 3600 * 1000);
    const end = new Date(start.getTime() + 1.5 * 3600 * 1000);
    const session = await prisma.lessonSession.create({
      data: {
        classType: 'LONG_TERM',
        venueId: venueOlympic.id,
        coachId: coachZhou.id,
        fixedClassId: fixedLongClass.id,
        title: fixedLongClass.name,
        startTime: start,
        endTime: end,
        status: 'COMPLETED',
        batchDistanceMeters: item.dist,
        commonSummary: '有氧耐力巡航 + 4x50m自由泳主项测验',
        rollcallAt: end,
      },
    });
    const att = await prisma.attendanceRecord.create({
      data: {
        sessionId: session.id,
        studentId: studentGuoguo.id,
        packageId: pkgGuoguoLong.id,
        attendanceStatus: 'PRESENT',
        deductStatus: 'CONFIRMED',
        deductLessons: 1,
        confirmedAt: new Date(end.getTime() + 3600 * 1000),
        confirmMethod: 'PARENT_MANUAL',
        coachFeeEarned: 35,
        distanceMeters: item.dist,
        coachComment: item.comment,
      },
    });
    await prisma.swimTimingLog.create({
      data: {
        studentId: studentGuoguo.id,
        attendanceId: att.id,
        stroke: 'FREESTYLE',
        distanceMeters: 50,
        durationSeconds: item.sec,
        recordedById: coachZhou.id,
        recordedAt: end,
        note: '50米标准池池边出发测验',
      },
    });
  }

  // 乐乐的2次历史已确认课次 + 1次刚刚点名【待家长确认】的1对1课次
  const leleHistory = [
    { daysAgo: 10, dist: 400, sec: 34.5, comment: '25米蛙泳换气抬头过高问题改善明显' },
    { daysAgo: 5, dist: 500, sec: 31.2, comment: '蹬夹水滑行距离变长，25米轻松游完' },
  ];
  for (const item of leleHistory) {
    const start = new Date(baseDay.getTime() - item.daysAgo * dayMs + 16 * 3600 * 1000);
    const end = new Date(start.getTime() + 3600 * 1000);
    const session = await prisma.lessonSession.create({
      data: {
        classType: 'ONE_ON_ONE',
        venueId: venueSunny.id,
        coachId: coachChen.id,
        title: '1对1私教 - 张乐乐',
        startTime: start,
        endTime: end,
        status: 'COMPLETED',
        batchDistanceMeters: item.dist,
        commonSummary: '蛙泳蹬夹水效强化与25m计时',
        rollcallAt: end,
      },
    });
    const att = await prisma.attendanceRecord.create({
      data: {
        sessionId: session.id,
        studentId: studentLele.id,
        packageId: pkgLele1v1.id,
        attendanceStatus: 'PRESENT',
        deductStatus: 'CONFIRMED',
        deductLessons: 1,
        confirmedAt: new Date(end.getTime() + 2 * 3600 * 1000),
        confirmMethod: 'PARENT_MANUAL',
        coachFeeEarned: 110,
        distanceMeters: item.dist,
        coachComment: item.comment,
      },
    });
    await prisma.swimTimingLog.create({
      data: {
        studentId: studentLele.id,
        attendanceId: att.id,
        stroke: 'BREASTSTROKE',
        distanceMeters: 25,
        durationSeconds: item.sec,
        recordedById: coachChen.id,
        recordedAt: end,
        note: '25米半标池蛙泳计时',
      },
    });
  }

  // 乐乐今天刚上完、等待张妈妈点击确认的课次
  const todayPendingStart = new Date(now.getTime() - 3 * 3600 * 1000);
  const todayPendingEnd = new Date(now.getTime() - 2 * 3600 * 1000);
  const pendingSession = await prisma.lessonSession.create({
    data: {
      classType: 'ONE_ON_ONE',
      venueId: venueSunny.id,
      coachId: coachChen.id,
      title: '1对1私教 - 张乐乐',
      startTime: todayPendingStart,
      endTime: todayPendingEnd,
      status: 'COMPLETED',
      batchDistanceMeters: 650,
      commonSummary: '首次挑战50米连续蛙泳配合，节奏非常棒！',
      rollcallAt: todayPendingEnd,
    },
  });
  const pendingAtt = await prisma.attendanceRecord.create({
    data: {
      sessionId: pendingSession.id,
      studentId: studentLele.id,
      packageId: pkgLele1v1.id,
      attendanceStatus: 'PRESENT',
      deductStatus: 'PENDING_CONFIRM',
      deductLessons: 1,
      autoConfirmDeadline: new Date(todayPendingEnd.getTime() + 24 * 3600 * 1000),
      coachFeeEarned: 110,
      distanceMeters: 650,
      coachComment: '今天乐乐成功连续游完3组50米蛙泳！回家记得练习岸上勾脚掌模仿20次/组。',
      skillUpdatesJson: JSON.stringify([{ nodeName: '蛙泳手腿呼吸完整配合15米', status: 'MASTERED' }]),
    },
  });
  await prisma.swimTimingLog.create({
    data: {
      studentId: studentLele.id,
      attendanceId: pendingAtt.id,
      stroke: 'BREASTSTROKE',
      distanceMeters: 25,
      durationSeconds: 28.9,
      recordedById: coachChen.id,
      recordedAt: todayPendingEnd,
      note: '25米蛙泳刷新个人最佳！',
    },
  });

  // 11. 发布未来 5 天陈教练和林馆长的 1对1 可约空闲时段 + 未来排课
  for (let d = 1; d <= 5; d++) {
    const targetDay = new Date(baseDay.getTime() + d * dayMs);
    for (const hour of [10, 14, 16, 17]) {
      const s = new Date(targetDay.getTime() + hour * 3600 * 1000);
      const e = new Date(s.getTime() + 3600 * 1000);
      // 第一天16点默认已被乐乐预约，方便演示未来待上课表与请假取消
      if (d === 1 && hour === 16) {
        const bookedSlot = await prisma.coachSlot.create({
          data: {
            coachId: coachChen.id,
            venueId: venueSunny.id,
            startTime: s,
            endTime: e,
            status: 'BOOKED',
          },
        });
        const futSession = await prisma.lessonSession.create({
          data: {
            classType: 'ONE_ON_ONE',
            venueId: venueSunny.id,
            coachId: coachChen.id,
            slotId: bookedSlot.id,
            title: '1对1私教 - 张乐乐',
            startTime: s,
            endTime: e,
            status: 'SCHEDULED',
          },
        });
        await prisma.attendanceRecord.create({
          data: {
            sessionId: futSession.id,
            studentId: studentLele.id,
            packageId: pkgLele1v1.id,
            attendanceStatus: 'BOOKED',
          },
        });
      } else {
        await prisma.coachSlot.create({
          data: {
            coachId: coachChen.id,
            venueId: venueSunny.id,
            startTime: s,
            endTime: e,
            status: 'OPEN',
          },
        });
      }
    }

    // 长训班未来排课（后天与第4天晚18:30）
    if (d === 2 || d === 4) {
      const ls = new Date(targetDay.getTime() + 18.5 * 3600 * 1000);
      const le = new Date(ls.getTime() + 1.5 * 3600 * 1000);
      const futLong = await prisma.lessonSession.create({
        data: {
          classType: 'LONG_TERM',
          venueId: venueOlympic.id,
          coachId: coachZhou.id,
          fixedClassId: fixedLongClass.id,
          title: fixedLongClass.name,
          startTime: ls,
          endTime: le,
          status: 'SCHEDULED',
        },
      });
      await prisma.attendanceRecord.create({
        data: {
          sessionId: futLong.id,
          studentId: studentGuoguo.id,
          packageId: pkgGuoguoLong.id,
          attendanceStatus: 'BOOKED',
        },
      });
    }
  }

  // 12. 初始站内通知与续费预警演示
  await prisma.appNotification.createMany({
    data: [
      {
        userId: parentZhang.id,
        type: 'CONFIRM_DEDUCT',
        title: '消课待确认：张乐乐 1对1私教课',
        content: '陈晓宇教练已完成课堂点名并提交训练评语（游进650米，25m蛙泳28.9秒），请确认消课，24小时后将自动确认。',
        relatedType: 'ATTENDANCE',
        relatedId: pendingAtt.id,
      },
      {
        userId: parentZhang.id,
        type: 'LOW_BALANCE',
        title: '课时余量提醒：张乐乐课包仅剩 2 节可用',
        content: '「1对1少儿蛙自启蒙私教包」当前剩余可用课时已不足 3 节，可联系教练或前台续课以保留固定时段。',
        relatedType: 'PACKAGE',
        relatedId: pkgLele1v1.id,
      },
      {
        userId: coachChen.id,
        type: 'LOW_BALANCE',
        title: '续费跟进提醒：学员张乐乐余课仅剩 2 节',
        content: '您名下学员张乐乐的1对1启蒙课包剩余可用2节，建议及时沟通后续进阶规划。',
        relatedType: 'PACKAGE',
        relatedId: pkgLele1v1.id,
      },
      {
        userId: managerUser.id,
        type: 'PACKAGE_APPROVAL',
        title: '待审批课包：陈晓宇教练提交了续课申请',
        content: '学员：张乐乐，申请开通「1对3蛙泳提高小班包(15节)」，实收 ¥1880，请核对财务收款后审批。',
        relatedType: 'PACKAGE_APPROVAL',
      },
    ],
  });

  console.log('🎉 青橙私教种子数据初始化完成！');
}

main()
  .catch((e) => {
    console.error(e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
