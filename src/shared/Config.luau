--!strict
-- Single typed source for every price, rate, distance and duration in the game.
-- Times are integer milliseconds unless a name says otherwise. Distances are studs.

local Config = {}

Config.Version = 1

Config.Session = {
	MaxHumans = 8,
	Seats = 8,
	TickHz = 20,
	BotReplaceDelayMs = 5_000,
	RejoinWindowMs = 30_000,
}

Config.World = {
	AltarRadius = 4,
	AltarHeight = 0.5,
	LeverRadius = 3.2,
	RingRadius = 15,
	RingHeight = 8,
	ArenaRadius = 42,
	CoverRadius = 22,
	CoverWidth = 6,
	CoverHeight = 4,
	CoverDepth = 2,
	BufferRadius = 52,
	RailStart = 8,
	RailEnd = 92,
	RailWidth = 5,
	WalkWidth = 5,
	NodeRadius = 61,
	NodeAngles = { 22.5, 142.5, 262.5 },
	NodeSize = 18,
	NodeRotateStep = 45,
	PlotRadius = 116,
	PlotWidth = 64,
	PlotDepth = 46,
	HomeRadius = 96,
	RespawnRadius = 48,
	ArenaHallY = -240,
	SlotColumns = 4,
	SlotRows = 3,
	MineralCount = 3,
}

Config.Movement = {
	WalkSpeed = 18,
	JumpHeight = 7,
	BodyRadius = 1.5,
	BodyHeight = 5,
	SlackStuds = 9, -- tolerated displacement beyond speed * time before a correction
	MaxReportHz = 20,
}

Config.Round = {
	PreviewMs = 5_000,
	ContestMs = 45_000,
	ResolveMs = 1_500,
	DeliveryMs = 4_000,
	ResetMs = 2_000,
	RecoveryMs = 8_000,
	BossWarningMs = 5_000,
	FirstRounds = 2,
}

Config.Capture = {
	GoalMs = 10_000,
	Cells = 10,
	HoldMs = 1_000,
	HoldRadius = 6,
	HoldHeight = 5,
	ProtectMs = 2_000,
	LeaveGraceMs = 350,
	KeepAliveMs = 200,
	KeepAliveTimeoutMs = 500,
	MaxGapMs = 250,
	BroadcastMs = 200,
}

Config.Participation = {
	CaptureMs = 500,
	ActivityMs = 5_000,
	CastMs = 600,
	MoveSpeed = 1.5,
	ActionLingerMs = 1_000,
}

Config.Combat = {
	MaxHp = 100,
	RespawnMs = 3_000,
	SpawnProtectMs = 2_000,
	RegenDelayMs = 5_000,
	RegenPerSecond = 10,
	ControlImmuneMs = 2_500,
	PushCap = 55,
	PushWindowMs = 1_000,
	AimAssistDegrees = 8,
	MuzzleHeight = 1.5,
	LineTolerance = 2,
	WeaponOdds = { common = 50, special = 40, ultra = 10 },
	ProjectileSpeed = 60,
}

Config.Recall = {
	CastMs = 2_000,
	CooldownMs = 20_000,
	AfterCombatMs = 5_000,
}

Config.Rewards = {
	PlaceShards = { [2] = 5, [3] = 3, [4] = 2, [5] = 2 },
	OtherShards = 1,
	TopWithoutWinner = 5,
	LegendaryCap = 3,
	LegendaryWindowSec = 600,
	AppliedKeepSec = 14 * 86_400,
	StaleRefSec = 600,
}

Config.ShardCost = { common = 6, uncommon = 10, rare = 15, epic = 22, legendary = 30, mythic = 45, secret = 60 }

Config.Odds = {
	Denominator = 10_000,
	central = { rare = 5_500, epic = 2_900, legendary = 1_200, mythic = 350, secret = 50 },
	economy = { common = 6_500, uncommon = 2_700, rare = 700, epic = 100 },
	first = { rare = 8_000, epic = 2_000 },
	legendaryPity = { legendary = 8_500, mythic = 1_400, secret = 100 },
	mythicPity = { mythic = 9_800, secret = 200 },
	LegendaryPityAfter = 6,
	MythicPityAfter = 24,
} :: { [string]: any }

Config.Economy = {
	StartCoins = 500,
	StartProducer = "F01",
	PracticeProducer = "F02",
	StartSlots = 5,
	MaxSlots = 12,
	SlotPrices = { [6] = 300, [7] = 3_000, [8] = 18_000, [9] = 90_000, [10] = 400_000, [11] = 1_800_000, [12] = 8_000_000 },
	EfficiencyPrices = { 1_200, 12_000, 100_000, 800_000, 5_000_000 },
	EfficiencyPercent = 10,
	StorageStart = 20,
	StorageStep = 10,
	StorageSteps = 8,
	StorageBasePrice = 2_000,
	StorageGrowth = 3,
	WarehousePassSlots = 30,
	InboxBlockBundles = 150,
	CoinCap = 10_000_000_000_000,
	CoinWarn = 9_000_000_000_000,
	DirectCraftSeconds = 60,
	DirectCraftLast = 20,
	RecycleDust = { common = 1, uncommon = 2, rare = 4, epic = 8, legendary = 16, mythic = 32, secret = 64, special = 40 },
	ShardPrice = { common = 2, uncommon = 4, rare = 8, epic = 15, legendary = 30, mythic = 65, secret = 120 },
	ShardDailyLimit = 10,
	OfflinePercent = 10,
	OfflineMaxSec = 8 * 3600,
	StarMult10 = { 10, 33, 109, 360, 1_190 },
	MaxStars = 5,
	RebirthMax = 10,
	RebirthPercent = 5,
	RebirthBaseUnique = 10,
	RebirthStepUnique = 4,
	RebirthBaseCoins = 1_000_000,
	StageUnique = { 1, 4, 8, 15, 25, 40, 55, 67 },
	EnvSkinPrice = 2_500_000,
	RailDecorPrice = 5_000_000,
	StatueStep = 10_000_000,
	StatueMax = 10,
}

Config.Mine = {
	HoldMs = 2_000,
	RespawnMs = 20_000,
	Coins = 30,
	Dust = 1,
	DustPerHour = 100,
	Radius = 7,
}

Config.Crown = {
	Window = 5,
	MinHumans = 3,
	Bounty = { [3] = 30, [4] = 60, [5] = 100 },
	StealWindowMs = 3_000,
	PairCooldownSec = 600,
	DailyCap = 200,
}

Config.Streak = {
	MinHumans = 2,
	Shield = 3,
	Foam = 5,
	FoamUses = 3,
	Shards = 10,
	ShardGift = 3,
}

Config.Nodes = {
	HoldMs = 800,
	WinMs = 3_000,
	ContestMs = 12_000,
	HoldRadius = 5,
	KeepRadius = 9,
	economy = { RespawnMs = 15_000 },
	gear = { RespawnMs = 20_000, LifeMs = 40_000, Choices = { "W01", "W03", "W05" }, ChoiceMs = 8_000 },
	research = { RespawnMs = 30_000, Dust = 4, DustPerHour = 120, OverflowCoins = 50 },
}

Config.Events = {
	IntervalSec = 300,
	Order = { "coinRain", "rainbow", "everyone", "boss", "chaos", "jackpot" },
	CoinRain = { DurationMs = 30_000, PerPlayer = 20, Coins = 25, PickRadius = 5 },
	ChaosSwapMs = 10_000,
	BossProducer = "F57",
	ArenaOffsetSec = 150,
}

Config.Boss = {
	BaseHp = 300,
	HpPerHuman = 180,
	DurationMs = 75_000,
	ToolDps = 10,
	ToolTickMs = 200,
	ToolRange = 25,
	ToolAimDegrees = 35,
	BeamEveryMs = 8_000,
	BeamWarnMs = 1_500,
	BeamSweepMs = 2_000,
	BeamSweepDegrees = 90,
	BeamDamage = 20,
	BeamLength = 42,
	BeamHalfWidth = 1.5,
	CoreEveryMs = 20_000,
	CoreMs = 3_000,
	CoreMult = 2,
	MinContribution = 30,
	WinDust = 15,
	LoseDust = 5,
}

Config.Arena = {
	IntervalSec = 300,
	Slots = 5,
	Budget = 100,
	MaxCopies = 2,
	MaxEntrants = 8,
	TickMs = 100,
	MaxMs = 45_000,
	Width = 24,
	Height = 10,
	LeftX = 2,
	RightX = 22,
	Rows = { 1, 3, 5, 7, 9 },
	RewardDust = { champion = 20, runnerUp = 12, semi = 8, other = 4 },
	RewardsPerDay = 6,
	Training = { "A", "A", "M", "M", "R" },
	Families = {
		A = { cost = 15, count = 5, hp = 30, attack = 5, periodMs = 1_000, range = 1, speed = 3 },
		M = { cost = 20, count = 1, hp = 180, attack = 20, periodMs = 1_200, range = 5, speed = 1 },
		R = { cost = 20, count = 2, hp = 70, attack = 11, periodMs = 1_000, range = 4, speed = 2 },
		D = { cost = 30, count = 1, hp = 230, attack = 25, periodMs = 1_500, range = 2, speed = 2 },
		O = { cost = 25, count = 1, hp = 115, attack = 32, periodMs = 1_400, range = 7, speed = 1 },
		W = { cost = 40, count = 1, hp = 360, attack = 36, periodMs = 1_800, range = 4, speed = 1 },
	} :: { [string]: { cost: number, count: number, hp: number, attack: number, periodMs: number, range: number, speed: number } },
	Bonus = { A = { O = 140 }, M = { D = 150, W = 150 }, R = { M = 150 }, O = { R = 140 } } :: { [string]: { [string]: number } },
	SplashRadius = 1.5,
	SplashTargets = 3,
	WhaleShield = 50,
	FrameTicks = 5,
}

Config.Season = {
	EpochUtc = 1_798_761_600, -- 2027-01-01T00:00:00Z
	Days = 28,
	StarsPerStep = 50,
	Steps = 12,
	DailyStars = 10,
	WeeklyStars = 30,
	Daily = { rounds = 3, place = 1, mine = 5 },
	Weekly = { kinds = 5, raid = 1, arena = 3 },
	-- What the factory menu puts first in each week of a season. Everything stays open all the time.
	Themes = {
		{ screen = "dex", args = { id = "F57" }, glyph = "book", skus = { "P01" } },
		{ screen = "research", args = { tab = "recipe", key = "X06" }, glyph = "flask", skus = { "P02", "P03" } },
		{ screen = "arena", args = {}, glyph = "swords", skus = { "P05" } },
		{ screen = "season", args = {}, glyph = "flag", skus = { "D02" } },
	} :: { { screen: string, args: { [string]: string }, glyph: string, skus: { string } } },
}

-- Habits between two people that are logged and pause bounties or trades for that pair only.
Config.Patterns = {
	Falls = 5, -- knocked out by the same person this often without hitting back
	FallWindowMs = 300_000,
	Trades = 4,
	Gifts = 3, -- trades where one side gives nothing
	TradeWindowMs = 1_800_000,
	PauseMs = 1_800_000,
	Beaten = 4, -- knocked out this often: show calmer ways to earn
	BeatenWindowMs = 180_000,
	HintGapMs = 600_000,
}

Config.Trade = {
	MaxItems = 3,
	MinUnique = 8,
	MinActiveSec = 3_600,
	DailyLimit = 5,
	RequestMs = 20_000,
	ReviewMs = 5_000,
	StuckAlertSec = 120,
	IdleMs = 120_000,
}

Config.Save = {
	LeaseSec = 90,
	LeaseRenewSec = 30,
	AutosaveMinSec = 45,
	AutosaveMaxSec = 60,
	RetryDelaysSec = { 1, 2, 4, 8 },
	SoftSizeBytes = 1_000_000,
	LoadRetrySec = 5,
	FreezeAfterSec = 60,
	CloseBudgetSec = 25,
}

Config.Bots = {
	Names = { "볼트", "리벳", "너트", "램프", "피스톤", "와셔", "코일" },
	NamesEn = { "Bolt", "Rivet", "Nut", "Lamp", "Piston", "Washer", "Coil" },
	-- index = number of humans; values are { central, aux, factory }
	Roles = {
		[0] = { 0, 0, 0 },
		[1] = { 2, 2, 3 },
		[2] = { 2, 2, 2 },
		[3] = { 2, 1, 2 },
		[4] = { 1, 1, 2 },
		[5] = { 1, 1, 1 },
		[6] = { 0, 0, 2 },
		[7] = { 0, 0, 1 },
		[8] = { 0, 0, 0 },
	},
	FirstRoundsCentral = 1,
	ThinkMs = 200,
	DepartMinMs = 2_000,
	DepartMaxMs = 5_000,
	WaitRadius = 20, -- where they stand before the lever opens
	ReactMinMs = 650,
	ReactMaxMs = 1_200,
	AimErrorDegrees = 12,
	SightStuds = 32,
	RetreatHp = 25,
	RetreatMs = 1_500,
	RepathMs = 1_500,
	GiveUpMs = 4_000,
	NoticeMs = 6_000,
	RepeatForgetMs = 1_000, -- the "twice in a row" penalty fades, or a lone person would be left alone
	ControlGapMs = 1_000,
	Score = { capture = 50, contest = 30, near = 15, repeatPenalty = -35 },
	Styles = { lever = 50, pusher = 30, guard = 20 },
}

Config.Net = {
	BurstSeconds = 2,
	PerSecond = { Capture = 12, Attack = 12, Manage = 4, Trade = 2, Interact = 8, Snapshot = 1 },
	MaxUids = 60,
	MaxString = 64,
}

Config.Client = {
	LodNear = 45,
	LodFar = 100,
	ProductPool = 48,
	SoundGapSec = 0.25,
	FieldOfView = 65,
}

return Config
