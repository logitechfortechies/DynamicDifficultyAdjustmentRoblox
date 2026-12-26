-- TownKit (edit-time tool, Dec 25 2026): every new model of the Yomikawa Ward. Made in Blender (Tools\ward_kit\town_kit.py and
-- town_part2/3/4.py, town_castle.py, packed by town_pack.py) and uploaded under Alex's account in a few big files.
--   local K = require(game.ServerStorage.TownKit)
--   K.buildAll()        -> ServerStorage.TownTemplates (TK_ building and street pieces, TF_ furniture, TS_ street things, TC_ castle, TD_ crushed cars)
--   K.unify(model, o)   -> puts the SAME materials and colours on any older model (WK_, LK_, AK_, HK_, SW_). One style for the whole Ward (Alex)
-- Nothing is Neon. Meshes never collide, the invisible "Collider" boxes do. Front = -Z, origin on the ground.
local InsertService = game:GetService("InsertService")
local SS = game:GetService("ServerStorage")
local K = {}
local M = Enum.Material
local rgb = Color3.fromRGB
K.PACKS = { 
	TOWN_A = { id = 137384337809196, pieces = { "TK_Wall", "TK_Win", "TK_WinB", "TK_Balcony", "TK_Door", "TK_Shop", "TK_Shutter", "TK_HoleA", "TK_HoleB", "TK_Gone", "TK_Post", "TK_Floor", "TK_Roof", "TK_FloorHole", "TK_Stair", "TK_Parapet", "TK_RoofBox", "TK_RoofGear", "TK_In", "TK_InDoor", "TK_InHole", "TK_RubbleL", "TK_RubbleS", "TK_Crater", "TK_Chunks" } },
	TOWN_M = { id = 82739207704737, pieces = { "TK_StairM" } },
	TOWN_B = { id = 111570079399353, pieces = { "TK_RoadA", "TK_RoadB", "TK_Walk", "TK_WalkCorner", "TK_Cross", "TK_Lane", "TK_Plaza", "TK_Ground", "TK_Stone", "TK_WellWall", "TK_WellFloor", "TK_Well", "TK_Tunnel", "TK_TunnelDoor", "TK_BigDoor", "TK_Hall", "TK_HallWall", "TK_HallColumn", "TK_Entry", "TK_Shoring", "TK_Scaffold", "TK_Pump", "TK_WorkLight", "TK_Timber", "TK_Lift", "TK_Viaduct", "TK_Mast", "TK_Train", "TK_Quay", "TK_Hedgehog", "TK_Wire", "TK_Planter" } },
	TOWN_F = { id = 102883236204446, pieces = { "TF_HospBed", "TF_Screen", "TF_Cabinet", "TF_Sofa", "TF_Shelf", "TF_ShelfDown", "TF_Fridge", "TF_Counter", "TF_Table", "TF_TableDown", "TF_Desk", "TF_Lockers", "TF_Bed", "TF_Rack", "TF_Pallet", "TF_Mess" } },
	TOWN_C = { id = 70692126041724, pieces = { "TC_Turret", "TC_Wall", "TC_Gate" } },
	TOWN_K = { id = 109556629474266, pieces = { "TC_Keep" } },
	TOWN_KB = { id = 103349791917814, pieces = { "TC_Base" } },
	TOWN_D = { id = 118858590937272, pieces = { "TD_Sedan", "TD_Hatch", "TD_Van", "TD_BoxTruck", "TD_Bus", "TK_Stump" } },
	TOWN_S = { id = 96925033266100, pieces = { "TS_Bikes", "TS_Bike", "TS_Scooter", "TS_PostBox", "TS_Phone", "TS_BusStop", "TS_TrafficLight", "TS_Sign", "TS_Fence", "TS_Bins", "TS_Dumpster", "TS_Board", "TS_Crates", "TS_Gas", "TS_Pots", "TS_Bags", "TS_Stroller", "TS_Kiosk" } },
	HK_Sedan = { id = 107135432226789, pieces = { "HK_Sedan" } },
	HK_Hatch = { id = 73329613973789, pieces = { "HK_Hatch" } },
	HK_Van = { id = 75976016134202, pieces = { "HK_Van" } },
	HK_BoxTruck = { id = 127010526629561, pieces = { "HK_BoxTruck" } },
	HK_Bus = { id = 111326483152916, pieces = { "HK_Bus" } },
	HK_Lamp = { id = 122962403660898, pieces = { "HK_Lamp" } },
	HK_Jersey = { id = 108054699404196, pieces = { "HK_Jersey" } },
	HK_Billboard = { id = 125283060778742, pieces = { "HK_Billboard" } },
	HK_Helipad = { id = 90489170830553, pieces = { "HK_Helipad" } },
	SW_Gate = { id = 113319589757834, pieces = { "SW_Gate" } },
	SW_Wall = { id = 97441378724996, pieces = { "SW_Wall" } },
	SW_Tower = { id = 98672925629510, pieces = { "SW_Tower" } },
	SW_Barracks = { id = 108186644561927, pieces = { "SW_Barracks" } },
	SW_Howitzer = { id = 81081915610946, pieces = { "SW_Howitzer" } },
	SW_Shells = { id = 136057341418103, pieces = { "SW_Shells" } },
	SW_Flag = { id = 121680569909272, pieces = { "SW_Flag" } },
	SW_FlagFed = { id = 117019952733549, pieces = { "SW_FlagFed" } },
	SW_Banner = { id = 109736456677183, pieces = { "SW_Banner" } },
	SW_Stretcher = { id = 120709364509594, pieces = { "SW_Stretcher" } },
	SW_Speaker = { id = 122401316817348, pieces = { "SW_Speaker" } },
	SW_Refugee = { id = 85687587138194, pieces = { "SW_Refugee" } },
	SW_Laundry = { id = 100412199646276, pieces = { "SW_Laundry" } },
	SW_Poster = { id = 136427676268516, pieces = { "SW_Poster" } },
	SW_WarBoard = { id = 120970570192781, pieces = { "SW_WarBoard" } },
}
K.DATA = {
	TK_Wall = { c = {{{0,6.5,0.5},{12,13,1}}} },
	TK_Win = { c = {{{0,6.5,0.5},{12,13,1}}} },
	TK_WinB = { c = {{{0,6.5,0.5},{12,13,1}}} },
	TK_Balcony = { c = {{{5.3,4.85,0.5},{1.4,9.5,1}},{{0,0.05,0.5},{12,0.1,1}},{{0,11.3,0.5},{12,3.4,1}},{{-3.1,4.85,0.5},{5.8,9.5,1}},{{0,-0.2,-1.8},{11.2,0.6,3.6}},{{0,1.9,-3.5},{11.2,3.6,0.3}},{{5.55,1.9,-1.8},{0.3,3.6,3.6}},{{-5.55,1.9,-1.8},{0.3,3.6,3.6}}} },
	TK_Door = { c = {{{4.85,5,0.5},{2.3,10,1}},{{0,11.5,0.5},{12,3,1}},{{-4.85,5,0.5},{2.3,10,1}}} },
	TK_Shop = { c = {{{5.7,4.8,0.5},{0.6,9.6,1}},{{0,11.3,0.5},{12,3.4,1}},{{-3.1,4.8,0.5},{5.8,9.6,1}}}, a = {{kind="sign",p={0,11.1,-1.17},r={1,0,0,0,1,0,0,0,1},s={11.1,1.8,0.1}}} },
	TK_Shutter = { c = {{{5.5,4.9,0.5},{1,9.8,1}},{{0,11.4,0.5},{12,3.2,1}},{{-5.5,4.9,0.5},{1,9.8,1}},{{0,7.252,0.5},{10,5.096,0.6}}}, a = {{kind="sign",p={0,11.5,-1.24},r={1,0,0,0,1,0,0,0,1},s={10.3,1.2,0.1}}} },
	TK_HoleA = { c = {{{4.657,6.5,0.5},{2.687,13,1}},{{-4.71,6.5,0.5},{2.58,13,1}},{{0,11.023,0.5},{12,3.953,1}}} },
	TK_HoleB = { c = {{{5.174,6.5,0.5},{1.652,13,1}},{{-4.897,6.5,0.5},{2.206,13,1}},{{0,10.492,0.5},{12,5.015,1}}} },
	TK_Gone = { c = {} },
	TK_Post = { c = {{{0,6.5,0},{1.5,13,1.5}}} },
	TK_Floor = { c = {{{0,-0.5,0},{12,1,12}}} },
	TK_Roof = { c = {{{0,-0.5,0},{12,1,12}}} },
	TK_FloorHole = { c = {{{0,-0.5,-5},{12,1,2}},{{0,-0.5,5},{12,1,2}},{{5,-0.5,0},{2,1,8}},{{-5,-0.5,0},{2,1,8}}} },
	TK_Stair = { c = {{{3,2.961,0.076},{5.4,0.8,9.407},{1,0,0,0,0.723,0.691,0,-0.691,0.723}},{{-3,10.039,0.076},{5.4,0.8,9.407},{1,0,0,0,-0.723,0.691,0,-0.691,-0.723}},{{0,6.1,4.6},{11.6,0.8,2.8}},{{0,12.5,-4.8},{12,1,2.4}},{{2.8,14.8,-3.5},{6,3.6,0.3}},{{5.9,14.8,1.2},{9.4,3.6,0.3},{0,0,1,0,1,0,-1,0,0}},{{-5.9,14.8,1.2},{9.4,3.6,0.3},{0,0,1,0,1,0,-1,0,0}}} },
	TK_Parapet = { c = {{{0,1.5,0.4},{12,3,0.9}}} },
	TK_RoofBox = { c = {{{3.25,4.5,-5.6},{5.5,9,0.8}},{{0,9.75,-5.6},{12,1.5,0.8}},{{-5.7,4.5,-5.6},{0.6,9,0.8}},{{5.6,5.25,0},{0.8,10.5,12}},{{-5.6,5.25,0},{0.8,10.5,12}},{{0,5.25,5.6},{12,10.5,0.8}},{{0,10.9,0},{13,0.8,13}}} },
	TK_RoofGear = { c = {{{3.4,1.2,1},{2.8,2.4,1.2}},{{-0.4,1.2,1},{2.8,2.4,1.2}},{{-3.6,0.7,3.6},{3,1.4,3}}} },
	TK_In = { c = {{{0,6,0},{12,12,0.7}}} },
	TK_InDoor = { c = {{{4.6,4.7,0},{2.8,9.4,0.7}},{{0,10.7,0},{12,2.6,0.7}},{{-4.6,4.7,0},{2.8,9.4,0.7}}} },
	TK_InHole = { c = {{{5.1,6,0},{1.8,12,0.7}},{{-5,6,0},{2,12,0.7}},{{0,10.7,0},{12,2.6,0.7}}} },
	TK_RubbleL = { c = {{{0,0.8,0},{44.16,1.8,33.12}},{{0,2.6,0},{36.653,1.8,27.49}},{{0,4.4,0},{29.146,1.8,21.859}},{{0,6.2,0},{21.638,1.8,16.229}},{{0,8,0},{14.131,1.8,10.598}}} },
	TK_RubbleS = { c = {{{0,0.45,0},{23.92,1.1,20.24}},{{0,1.55,0},{19.854,1.1,16.799}},{{0,2.65,0},{15.787,1.1,13.358}},{{0,3.75,0},{11.721,1.1,9.918}},{{0,4.85,0},{7.654,1.1,6.477}}} },
	TK_Crater = { c = {} },
	TK_Chunks = { c = {} },
	TK_StairM = { c = {{{3,2.961,0.076},{5.4,0.8,9.407},{1,0,0,0,0.723,0.691,0,-0.691,0.723}},{{-3,10.039,0.076},{5.4,0.8,9.407},{1,0,0,0,-0.723,0.691,0,-0.691,-0.723}},{{0,6.1,4.6},{11.6,0.8,2.8}},{{0,12.5,-4.8},{12,1,2.4}},{{5.9,14.8,1.2},{9.4,3.6,0.3},{0,0,1,0,1,0,-1,0,0}},{{-5.9,14.8,1.2},{9.4,3.6,0.3},{0,0,1,0,1,0,-1,0,0}}} },
	TK_RoadA = { c = {{{0,-0.35,0},{24,1.2,40}}} },
	TK_RoadB = { c = {{{0,-0.35,0},{24,1.2,40}}} },
	TK_Walk = { c = {{{0,0.25,0},{24,1.2,8}}} },
	TK_WalkCorner = { c = {{{-0.4,0.25,0.4},{7.2,1.2,7.2}}} },
	TK_Cross = { c = {{{0,-0.35,0},{56,1.2,56}}} },
	TK_Lane = { c = {{{0,-0.35,0},{24,1.2,28}}} },
	TK_Plaza = { c = {{{0,-0.3,0},{24,1.2,24}}} },
	TK_Ground = { c = {{{0,0.35,0},{12,1,12}}} },
	TK_Stone = { c = {{{0,7.959,2.148},{24,16.5,3},{1,0,0,0,0.993,-0.118,0,0.118,0.993}}} },
	TK_WellWall = { c = {{{13.498,15,0.498},{9.2,31,3.2},{0.957,0,0.29,0,1,0,-0.29,0,0.957}},{{4.558,15,2.276},{9.2,31,3.2},{0.995,0,0.098,0,1,0,-0.098,0,0.995}},{{-4.558,15,2.276},{9.2,31,3.2},{0.995,0,-0.098,0,1,0,0.098,0,0.995}},{{-13.498,15,0.498},{9.2,31,3.2},{0.957,0,-0.29,0,1,0,0.29,0,0.957}}} },
	TK_WellFloor = { c = {{{0,-0.55,0},{93,1,93}}} },
	TK_Well = { c = {{{-8.6,2,0},{2.4,4.1,4.7}},{{-7.448,2,4.3},{2.4,4.1,4.7},{0.866,0,0.5,0,1,0,-0.5,0,0.866}},{{-4.3,2,7.448},{2.4,4.1,4.7},{0.5,0,0.866,0,1,0,-0.866,0,0.5}},{{0,2,8.6},{2.4,4.1,4.7},{0,0,1,0,1,0,-1,0,0}},{{4.3,2,7.448},{2.4,4.1,4.7},{-0.5,0,0.866,0,1,0,-0.866,0,-0.5}},{{7.448,2,4.3},{2.4,4.1,4.7},{-0.866,0,0.5,0,1,0,-0.5,0,-0.866}},{{8.6,2,0},{2.4,4.1,4.7},{-1,0,0,0,1,0,0,0,-1}},{{7.448,2,-4.3},{2.4,4.1,4.7},{-0.866,0,-0.5,0,1,0,0.5,0,-0.866}},{{4.3,2,-7.448},{2.4,4.1,4.7},{-0.5,0,-0.866,0,1,0,0.866,0,-0.5}},{{0,2,-8.6},{2.4,4.1,4.7},{0,0,-1,0,1,0,1,0,0}},{{-4.3,2,-7.448},{2.4,4.1,4.7},{0.5,0,-0.866,0,1,0,0.866,0,0.5}},{{-7.448,2,-4.3},{2.4,4.1,4.7},{0.866,0,-0.5,0,1,0,0.5,0,0.866}},{{0,-0.2,0},{14,1.4,14}},{{-13.046,4.6,3.471},{1.4,9.4,1.4}},{{-3.518,4.6,13.034},{1.4,9.4,1.4}},{{9.529,4.6,9.563},{1.4,9.4,1.4}},{{13.046,4.6,-3.471},{1.4,9.4,1.4}},{{3.518,4.6,-13.034},{1.4,9.4,1.4}},{{-9.529,4.6,-9.563},{1.4,9.4,1.4}}} },
	TK_Tunnel = { c = {{{9.4,7,0},{1,14.6,24}},{{9.4,7,0},{1,14.6,24}},{{9.4,7,0},{1,14.6,24}},{{-9.4,7,0},{1,14.6,24}},{{-9.4,7,0},{1,14.6,24}},{{-9.4,7,0},{1,14.6,24}},{{0,-0.5,0},{20,1,24}},{{0,14.3,0},{20,1.2,24}},{{7.468,12.92,0},{6,1,24},{0.743,0.669,0,-0.669,0.743,0,0,0,1}},{{-7.468,12.92,0},{6,1,24},{0.743,-0.669,0,0.669,0.743,0,0,0,1}}}, a = {{kind="light",p={1.4,12.2,0},r={1,0,0,0,1,0,0,0,1},s={1,1,1}}} },
	TK_TunnelDoor = { c = {{{7.75,5.25,0.7},{6.5,10.5,1.4}},{{0,-0.5,0.7},{22,1,1.4}},{{0,13.25,0.7},{22,5.5,1.4}},{{-7.75,5.25,0.7},{6.5,10.5,1.4}}}, a = {{kind="sign",p={0,13.2,-0.7},r={1,0,0,0,1,0,0,0,1},s={7.6,1.8,0.1}}} },
	TK_BigDoor = { c = {{{0,5.25,0},{9,10.5,1}}} },
	TK_Hall = { c = {{{0,-0.5,0},{24,1,24}},{{0,14.6,0},{24,1.2,24}}}, a = {{kind="light",p={-6,12.2,0},r={1,0,0,0,1,0,0,0,1},s={1,1,1}}} },
	TK_HallWall = { c = {{{0,7,0.5},{24,14,1}}}, a = {{kind="poster",p={7.5,6,-0.36},r={1,0,0,0,1,0,0,0,1},s={4.5,6.1,0.1}},{kind="poster",p={0,6,-0.36},r={1,0,0,0,1,0,0,0,1},s={4.5,6.1,0.1}},{kind="poster",p={-7.5,6,-0.36},r={1,0,0,0,1,0,0,0,1},s={4.5,6.1,0.1}}} },
	TK_HallColumn = { c = {{{0,6.7,0},{2.4,13.4,2.4}}} },
	TK_Entry = { c = {{{0,-5.815,6.753},{17.6,0.8,17.804},{1,0,0,0,0.786,-0.618,0,0.618,0.786}},{{0,-11.45,17},{17.6,1,6}},{{0,-16.815,26.753},{17.6,0.8,17.804},{1,0,0,0,0.786,-0.618,0,0.618,0.786}},{{9.4,-9.6,17},{1.2,26,34}},{{-9.4,-9.6,17},{1.2,26,34}},{{0,1.2,27.5},{20,1,13.4}},{{0,-2.2,21.4},{17.6,6.2,0.8}},{{0,12.4,10.8},{20.4,0.4,24.4},{1,0,0,0,0.999,-0.052,0,0.052,0.999}}}, a = {{kind="sign",p={0,11.6,-1.52},r={1,0,0,0,1,0,0,0,1},s={17.5,2.1,0.1}}} },
	TK_Shoring = { c = {{{0,12.5,0.5},{24,27,1.4}}} },
	TK_Scaffold = { c = {{{7,11,-3.2},{0.4,22,0.4}},{{7,11,3.2},{0.4,22,0.4}},{{0,11,-3.2},{0.4,22,0.4}},{{0,11,3.2},{0.4,22,0.4}},{{-7,11,-3.2},{0.4,22,0.4}},{{-7,11,3.2},{0.4,22,0.4}},{{0,9.15,0.95},{14.8,0.3,4.4}},{{3.6,9.15,-2.2},{7.5,0.3,2.4}},{{0,18.15,0.95},{14.8,0.3,4.4}},{{-3.6,18.15,-2.2},{7.5,0.3,2.4}},{{-3.18,4.409,-2.2},{2.2,0.8,11.64},{0,-0.799,0.601,0,0.601,0.799,-1,0,0}},{{3.184,13.554,-2.2},{2.2,0.8,11.402},{0,0.789,-0.614,0,0.614,0.789,1,0,0}}} },
	TK_Pump = { c = {{{0,2,0},{7.4,4,3.8}}}, a = {{kind="svc",p={1.6,4.4,-2.2},r={1,0,0,0,1,0,0,0,1},s={1,1,1},id="pump"}} },
	TK_WorkLight = { c = {{{0,3,0},{1.4,6,1.4}}}, a = {{kind="light",p={0,8.6,-1.4},r={1,0,0,0,1,0,0,0,1},s={1,1,1}}} },
	TK_Timber = { c = {{{7.14,6.584,0},{1.3,13.4,1.3},{0.998,-0.07,0,0.07,0.998,0,0,0,1}},{{-7.14,6.584,0},{1.3,13.4,1.3},{0.998,0.07,0,-0.07,0.998,0,0,0,1}},{{0,13.6,0},{17.4,1.5,1.5}}} },
	TK_Lift = { c = {{{0,-0.35,0},{14,0.7,12}},{{6.9,2.1,0},{11.8,4.2,0.3},{0,0,1,0,1,0,-1,0,0}},{{-6.9,2.1,0},{11.8,4.2,0.3},{0,0,1,0,1,0,-1,0,0}},{{0,2.1,5.9},{13.8,4.2,0.3}},{{6.8,7,5.6},{0.7,14,0.7}},{{-6.8,7,5.6},{0.7,14,0.7}}}, a = {{kind="svc",p={-5.6,3.6,-5.1},r={1,0,0,0,1,0,0,0,1},s={1,1,1},id="lift"}} },
	TK_Viaduct = { c = {{{0,19,0},{24,2,22}},{{0,21.5,-10.7},{24,3.2,0.8}},{{0,21.5,10.7},{24,3.2,0.8}},{{0,8.5,-6.5},{3.6,17,3.6}},{{0,8.5,6.5},{3.6,17,3.6}}} },
	TK_Mast = { c = {} },
	TK_Train = { c = {{{0,2,0},{56,0.8,9.6}},{{25,6.2,-4.6},{6,7.6,0.4}},{{0,11,-4.6},{56,2,0.4}},{{11.75,6.2,-4.6},{10.5,7.6,0.4}},{{-3.75,6.2,-4.6},{10.5,7.6,0.4}},{{-17.25,6.2,-4.6},{6.5,7.6,0.4}},{{-26.75,6.2,-4.6},{2.5,7.6,0.4}},{{11.75,3.6,-3.6},{9.7,2.2,1.8}},{{-3.75,3.6,-3.6},{9.7,2.2,1.8}},{{-17.25,3.6,-3.6},{5.7,2.2,1.8}},{{-25,6.2,4.6},{6,7.6,0.4},{-1,0,0,0,1,0,0,0,-1}},{{0,11,4.6},{56,2,0.4},{-1,0,0,0,1,0,0,0,-1}},{{-11.75,6.2,4.6},{10.5,7.6,0.4},{-1,0,0,0,1,0,0,0,-1}},{{3.75,6.2,4.6},{10.5,7.6,0.4},{-1,0,0,0,1,0,0,0,-1}},{{17.25,6.2,4.6},{6.5,7.6,0.4},{-1,0,0,0,1,0,0,0,-1}},{{26.75,6.2,4.6},{2.5,7.6,0.4},{-1,0,0,0,1,0,0,0,-1}},{{-11.75,3.6,3.6},{9.7,2.2,1.8},{-1,0,0,0,1,0,0,0,-1}},{{3.75,3.6,3.6},{9.7,2.2,1.8},{-1,0,0,0,1,0,0,0,-1}},{{17.25,3.6,3.6},{5.7,2.2,1.8},{-1,0,0,0,1,0,0,0,-1}},{{0,12.8,0},{56,1.6,9.6}},{{27.8,7.2,-3.4},{0.4,9.6,2.8}},{{27.8,7.2,3.4},{0.4,9.6,2.8}},{{-27.8,7.2,-3.4},{0.4,9.6,2.8}},{{-27.8,7.2,3.4},{0.4,9.6,2.8}}} },
	TK_Quay = { c = {{{0,-8.75,5.5},{24,18,13}},{{8,1,1.6},{1.6,2.4,1.6}},{{-8,1,1.6},{1.6,2.4,1.6}}} },
	TK_Hedgehog = { c = {{{0,2.2,0},{3.4,4.4,3.4}}} },
	TK_Wire = { c = {{{0,1.6,0},{14,3.2,2.6}}} },
	TK_Planter = { c = {{{0,0.95,0},{9,1.9,3.4}}} },
	TF_HospBed = { c = {{{0,1.5,0},{3.8,3,7.8}}} },
	TF_Screen = { c = {{{0,3.6,0},{7,7,0.4}}} },
	TF_Cabinet = { c = {{{0,3.6,0.1},{4.4,7.2,1.9}}} },
	TF_Sofa = { c = {{{0,1.4,0},{8.6,2.8,3.2}}} },
	TF_Shelf = { c = {{{0,2.9,0},{11,5.6,3}}} },
	TF_ShelfDown = { c = {{{0,1,-0.6},{11,1.8,5.4}}} },
	TF_Fridge = { c = {{{0,4.4,0},{11,8.6,2.3}}} },
	TF_Counter = { c = {{{0,1.85,0},{10,3.7,2.6}}} },
	TF_Table = { c = {{{0,1.7,0},{7,3.2,3.6}}} },
	TF_TableDown = { c = {{{0,1.9,0.1},{7,3.6,1}}} },
	TF_Desk = { c = {{{0,1.65,0},{6.4,3.1,3}}} },
	TF_Lockers = { c = {{{0,3.8,0},{8,7.4,1.9}}} },
	TF_Bed = { c = {{{0,1.1,0},{5.2,2,8.6}}} },
	TF_Rack = { c = {{{4.5,5.6,0},{0.5,11,4.4}},{{-4.5,5.6,0},{0.5,11,4.4}},{{2.2,1.405,0},{5,2.41,4.6},{0,0,1,0,1,0,-1,0,0}},{{-2.2,1.405,0},{5,2.41,4.6},{0,0,1,0,1,0,-1,0,0}},{{0,4.955,0},{9,0.6,4.4}},{{-2.2,6.46,0},{5,2.41,4.6},{0,0,1,0,1,0,-1,0,0}},{{0,9.61,0},{9,0.6,4.4}},{{2.2,11.115,0},{5,2.41,4.6},{0,0,1,0,1,0,-1,0,0}}} },
	TF_Pallet = { c = {{{0,2.23,0},{5,4.26,4.6}}} },
	TF_Mess = { c = {{{3.444,0.996,1.061},{2.452,1.792,1.791},{0.688,0,0.726,0,1,0,-0.726,0,0.688}},{{3.229,0.845,-2.508},{2.085,1.49,1.817},{0.965,0,0.261,0,1,0,-0.261,0,0.965}}} },
	TC_Turret = { c = {{{0,8,0},{26,16,22}},{{0,24,0},{18,18,14.4}}} },
	TC_Wall = { c = {{{0,7.5,1.5},{24,17,2.8}}} },
	TC_Gate = { c = {{{15,8.2,0},{14,17.6,12}},{{-15,8.2,0},{14,17.6,12}},{{0,23.5,0},{42,13,13.2}}} },
	TC_Keep = { c = {{{0,8.5,0},{84,17,68}},{{0,31.5,0},{70,15,55}},{{0,51.5,0},{56,14,43}},{{0,70.5,0},{43,13,32}},{{0,87.5,0},{30,12,22}}} },
	TC_Base = { c = {{{0,4.25,0},{116.846,8.55,100.846}},{{0,12.75,0},{110.598,8.55,94.598}},{{0,21.25,0},{105.498,8.55,89.498}},{{0,29.75,0},{101.546,8.55,85.546}}} },
	TD_Sedan = { c = {{{0,0.813,0},{9.5,1.626,21.123}}} },
	TD_Hatch = { c = {{{0,1.039,0},{9.5,2.079,21.227}}} },
	TD_Van = { c = {{{0,1.081,0},{9.5,2.163,20.907}}} },
	TD_BoxTruck = { c = {{{0,1.679,0},{9.5,3.357,42.078}}} },
	TD_Bus = { c = {{{0,2.249,0},{9.5,4.497,44.267}}} },
	TK_Stump = { c = {{{0,0.8,0},{2.2,1.6,2.2}}} },
	TS_Bikes = { c = {{{0,1.6,0},{9,3.2,4.6}}} },
	TS_Bike = { c = {{{0,0.4,0},{3,0.8,5}}} },
	TS_Scooter = { c = {{{0,1.7,0.2},{1.8,3.4,6.4}}} },
	TS_PostBox = { c = {{{0,2.8,0},{2.4,5.6,2}}} },
	TS_Phone = { c = {{{0,4.3,1.6},{3.6,8.6,0.4}},{{1.7,4.3,0},{0.4,8.6,3.6}},{{-1.7,4.3,0},{0.4,8.6,3.6}},{{0,8.4,0},{3.7,0.9,3.7}}} },
	TS_BusStop = { c = {{{0,4.6,1.8},{15.4,9.2,0.6}},{{0,9.3,0.3},{16.4,0.5,5}},{{1,1,0.8},{11,2,1.5}}}, a = {{kind="poster",p={-6,5.4,1.33},r={1,0,0,0,1,0,0,0,1},s={2.3,4,0.1}}} },
	TS_TrafficLight = { c = {{{0,8.7,0},{0.9,17.5,0.9}}} },
	TS_Sign = { c = {{{0,4.8,0},{0.6,9.6,0.6}}} },
	TS_Fence = { c = {{{0,1.7,0},{8.2,3.4,0.5}}} },
	TS_Bins = { c = {{{0,2,0},{6.8,4,2}}} },
	TS_Dumpster = { c = {{{0,2.4,0},{8.6,4.8,5.6}}} },
	TS_Board = { c = {{{0,2.1,0},{2.8,4.2,2.4}}}, a = {{kind="board",p={0,2.2,-1},r={1,0,0,0,1,0,0,0,1},s={2.2,3.2,0.1}}} },
	TS_Crates = { c = {{{0,2.2,-0.6},{5,4.4,4}}} },
	TS_Gas = { c = {{{0,2.7,0},{3.6,5.4,1.7}}} },
	TS_Pots = { c = {{{0,0.6,0},{8.4,1.2,1.4}}} },
	TS_Bags = { c = {{{1.2,1,0},{4.6,2,2.2}}} },
	TS_Stroller = { c = {{{0,1.6,0},{1.9,3.2,3}}} },
	TS_Kiosk = { c = {{{0,2.1,0.6},{9,4.4,4.6}},{{0,6.6,2.8},{9,5,0.4}},{{0,9.2,0.6},{10.4,0.5,7}}}, a = {{kind="sign",p={0,8.6,-3},r={1,0,0,0,1,0,0,0,1},s={9.6,1.2,0.1}}} },
	HK_Sedan = { c = {{{0,2.5,0},{8,3.6,20.6}},{{0,5.3,1.7},{7.2,2.4,7}}} },
	HK_Hatch = { c = {{{0,2.65,0},{7.6,3.9,17}},{{0,5.9,2.1},{6.84,3,10.2}}} },
	HK_Van = { c = {{{0,3,0},{8.4,4.4,20.4}},{{0,7.1,2.2},{7.56,4.2,16}}} },
	HK_BoxTruck = { c = {{{0,6.2,-12.8},{9.6,9.6,8.4}},{{0,3.1,4.7},{10,1,24.6}},{{0,14.15,4.7},{10,0.4,24.6}},{{4.88,8.8,4.7},{0.4,10.4,24.6}},{{-4.88,8.8,4.7},{0.4,10.4,24.6}},{{0,8.8,-7.48},{10,10.4,0.4}},{{0,1.572,20.409},{6.4,0.6,7.9},{1,0,0,0,0.889,-0.457,0,0.457,0.889}},{{2.9,4.525,-4.4},{3,1.85,2.8},{0.991,0,-0.136,0,1,0,0.136,0,0.991}},{{-2.6,4.525,-4.6},{3,1.85,2.8},{0.998,0,-0.063,0,1,0,0.063,0,0.998}},{{3,4.525,1.4},{3,1.85,2.8},{1,0,0.028,0,1,0,-0.028,0,1}}}, a = {{kind="loot",p={-2.6,3.6,3},r={1,0,0,0,1,0,0,0,1},s={1,1,1}},{kind="loot",p={3,3.6,8},r={1,0,0,0,1,0,0,0,1},s={1,1,1}}} },
	HK_Bus = { c = {{{-5.7,3.95,-23.2},{0.4,5.3,1.6}},{{-5.7,5.9,-14.9},{0.4,1.4,5}},{{-5.7,3.95,-7.2},{0.4,5.3,10.4}},{{-5.7,3.95,7.25},{0.4,5.3,6.5}},{{-5.7,5.15,13},{0.4,2.9,5}},{{-5.7,3.95,19.75},{0.4,5.3,8.5}},{{-5.7,5.15,-14.9},{0.4,2.9,5}},{{5.7,3.95,0},{0.4,5.3,48}},{{0,3,0},{11.4,0.8,48}},{{0,13.8,0},{11.4,0.6,48}},{{5.7,9.75,-23.7},{0.4,6.3,0.5}},{{5.7,9.75,-18.433},{0.4,6.3,0.5}},{{5.7,9.75,-13.167},{0.4,6.3,0.5}},{{5.7,9.75,-7.9},{0.4,6.3,0.5}},{{5.7,9.75,-2.633},{0.4,6.3,0.5}},{{5.7,9.75,2.633},{0.4,6.3,0.5}},{{5.7,9.75,7.9},{0.4,6.3,0.5}},{{5.7,9.75,13.167},{0.4,6.3,0.5}},{{5.7,9.75,18.433},{0.4,6.3,0.5}},{{5.7,9.75,23.7},{0.4,6.3,0.5}},{{5.7,9.75,-21.067},{0.3,6.3,4.767}},{{5.7,9.75,0},{0.3,6.3,4.767}},{{5.7,9.75,5.267},{0.3,6.3,4.767}},{{5.7,9.75,10.533},{0.3,6.3,4.767}},{{5.7,9.75,15.8},{0.3,6.3,4.767}},{{-5.7,9.75,-23.7},{0.4,6.3,0.5}},{{-5.7,9.75,-13.167},{0.4,6.3,0.5}},{{-5.7,9.75,-7.9},{0.4,6.3,0.5}},{{-5.7,9.75,-2.633},{0.4,6.3,0.5}},{{-5.7,9.75,7.9},{0.4,6.3,0.5}},{{-5.7,9.75,13.167},{0.4,6.3,0.5}},{{-5.7,9.75,18.433},{0.4,6.3,0.5}},{{-5.7,9.75,23.7},{0.4,6.3,0.5}},{{-5.7,9.75,-10.533},{0.3,6.3,4.767}},{{-5.7,9.75,10.533},{0.3,6.3,4.767}},{{-5.7,9.75,15.8},{0.3,6.3,4.767}},{{-5.7,9.75,21.067},{0.3,6.3,4.767}},{{-4.7,1.9,-19.9},{2.4,1.2,5}},{{-7.3,0.7,-19.9},{4.4,0.4,5},{0.839,-0.545,0,0.545,0.839,0,0,0,1}},{{-4.7,1.9,1},{2.4,1.2,6}},{{-7.3,0.7,1},{4.4,0.4,6},{0.839,-0.545,0,0.545,0.839,0,0,0,1}},{{0,4,-24},{11.4,5.4,0.6}},{{0,9.4,-24},{11.4,5.6,0.4}},{{0,7.4,24},{11.4,12.4,0.6}},{{3.7,5.3,-13.6},{3.6,3.8,2.2}},{{-4.1,5.3,-13.6},{1.9,3.8,2.2}},{{3.7,5.3,-9},{3.6,3.8,2.2}},{{-4.1,5.3,-9},{1.9,3.8,2.2}},{{3.7,5.3,-4.4},{3.6,3.8,2.2}},{{-4.1,5.3,-4.4},{1.9,3.8,2.2}},{{3.7,5.3,0.2},{3.6,3.8,2.2}},{{3.7,5.3,4.8},{3.6,3.8,2.2}},{{3.7,5.3,9.4},{3.6,3.8,2.2}},{{-4.1,5.3,9.4},{1.9,3.8,2.2}},{{3.7,5.3,14},{3.6,3.8,2.2}},{{-4.1,5.3,14},{1.9,3.8,2.2}},{{3.7,5.3,18.6},{3.6,3.8,2.2}},{{-4.1,5.3,18.6},{1.9,3.8,2.2}},{{0,5.2,22.2},{10.4,3.6,2.8}},{{3,5.2,-20.6},{5,3.6,6.4}}}, a = {{kind="sign",p={0,12.7,-24.42},r={1,0,0,0,1,0,0,0,1},s={7.2,0.9,0.1}},{kind="loot",p={0,3.4,17.6},r={1,0,0,0,1,0,0,0,1},s={1,1,1}},{kind="loot",p={-0.4,3.4,-11},r={1,0,0,0,1,0,0,0,1},s={1,1,1}}} },
	HK_Lamp = { c = {{{0,10.5,0},{1,21,1}}}, a = {{kind="light",p={0,22.6,-10.5},r={1,0,0,0,1,0,0,0,1},s={1,1,1}}} },
	HK_Jersey = { c = {{{0,1.9,0},{12,3.8,1.6}}} },
	HK_Billboard = { c = {{{13,9,0},{1.6,18,1.6}},{{-13,9,0},{1.6,18,1.6}},{{0,27,-1.2},{43,17,1.6}}}, a = {{kind="sign",p={0,27,-1.78},r={1,0,0,0,1,0,0,0,1},s={41,15.4,0.1}}} },
	HK_Helipad = { c = {{{0,0.35,0},{44,0.7,44}},{{22.7,0.28,0},{2.2,0.3,44},{0.914,0.407,0,-0.407,0.914,0,0,0,1}},{{0,0.28,-22.7},{44,0.3,2.2},{1,0,0,0,0.914,0.407,0,-0.407,0.914}},{{-22.7,0.28,0},{2.2,0.3,44},{0.914,-0.407,0,0.407,0.914,0,0,0,1}},{{0,0.28,22.7},{44,0.3,2.2},{1,0,0,0,0.914,-0.407,0,0.407,0.914}},{{-25.6,2.2,4},{2.2,4.4,3}}}, a = {{kind="light",p={0,12,0},r={1,0,0,0,1,0,0,0,1},s={1,1,1}}} },
	SW_Gate = { c = {{{19,11,0},{8,22,9}},{{13.681,7.4,-3.336},{13,14,0.8},{0.139,0,-0.99,0,1,0,0.99,0,0.139}},{{-19,11,0},{8,22,9}},{{-13.681,7.4,-3.336},{13,14,0.8},{0.139,0,0.99,0,1,0,-0.99,0,0.139}},{{0,20,0},{30.4,4.4,6}},{{0,24.6,-3.2},{30,3.6,0.3}},{{0,24.6,3.2},{30,3.6,0.3}}}, a = {{kind="banner",p={19,20.4,-4.9},r={1,0,0,0,1,0,0,0,1},s={6.4,17,0.1}},{kind="banner",p={19,20.4,4.9},r={-1,0,0,0,1,0,0,0,-1},s={6.4,17,0.1}},{kind="banner",p={-19,20.4,-4.9},r={1,0,0,0,1,0,0,0,1},s={6.4,17,0.1}},{kind="banner",p={-19,20.4,4.9},r={-1,0,0,0,1,0,0,0,-1},s={6.4,17,0.1}},{kind="sign",p={0,20,-3.47},r={1,0,0,0,1,0,0,0,1},s={24.5,2.9,0.1}},{kind="sign",p={0,20,3.47},r={-1,0,0,0,1,0,0,0,-1},s={24.5,2.9,0.1}},{kind="npc",p={7,23,0},r={1,0,0,0,1,0,0,0,1},s={1,1,1}},{kind="npc",p={-7,23,0},r={1,0,0,0,1,0,0,0,1},s={1,1,1}},{kind="light",p={11,15.5,0},r={1,0,0,0,1,0,0,0,1},s={1,1,1}},{kind="light",p={-11,15.5,0},r={1,0,0,0,1,0,0,0,1},s={1,1,1}}} },
	SW_Wall = { c = {{{0,9,0},{40,18,1.8}}}, a = {{kind="poster",p={5,6.6,-0.9},r={1,0,0,0,1,0,0,0,1},s={4.4,6,0.1}},{kind="poster",p={-5,6.6,-0.9},r={1,0,0,0,1,0,0,0,1},s={4.4,6,0.1}},{kind="banner",p={0,14.4,-1.4},r={1,0,0,0,1,0,0,0,1},s={7,12,0.1}}} },
	SW_Tower = { c = {{{5.4,11,-5.4},{1,22,1}},{{5.4,11,5.4},{1,22,1}},{{-5.4,11,-5.4},{1,22,1}},{{-5.4,11,5.4},{1,22,1}},{{0,22.1,0},{13,0.6,13}},{{0,24,-6.3},{13,3.6,0.5}},{{0,24,6.3},{13,3.6,0.5}},{{6.3,24,0},{0.5,3.6,13}},{{-6.3,24,0},{0.5,3.6,13}}}, a = {{kind="spot",p={-4.6,28.151,-6.774},r={1,0,0,0,0.978,0.208,0,-0.208,0.978},s={1,1,1}},{kind="npc",p={0,22.4,-2},r={1,0,0,0,1,0,0,0,1},s={1,1,1}}} },
	SW_Barracks = { c = {{{0,0,0},{22,0.4,34}},{{11,3.8,0},{0.4,7.6,34}},{{5.5,10.7,0},{12.627,0.3,34},{0.871,0.491,0,-0.491,0.871,0,0,0,1}},{{-11,3.8,0},{0.4,7.6,34}},{{-5.5,10.7,0},{12.627,0.3,34},{0.871,-0.491,0,0.491,0.871,0,0,0,1}},{{0,4.8,17},{22,9.6,0.4}},{{7.6,1.4,-12},{3,2.4,6.8},{0,0,1,0,1,0,-1,0,0}},{{2.9,1,-12},{1.9,1.6,2.9}},{{7.6,1.4,-4},{3,2.4,6.8},{0,0,1,0,1,0,-1,0,0}},{{2.9,1,-4},{1.9,1.6,2.9}},{{7.6,1.4,4},{3,2.4,6.8},{0,0,1,0,1,0,-1,0,0}},{{2.9,1,4},{1.9,1.6,2.9}},{{7.6,1.4,12},{3,2.4,6.8},{0,0,1,0,1,0,-1,0,0}},{{2.9,1,12},{1.9,1.6,2.9}},{{-7.6,1.4,-12},{3,2.4,6.8},{0,0,1,0,1,0,-1,0,0}},{{-2.9,1,-12},{1.9,1.6,2.9}},{{-7.6,1.4,-4},{3,2.4,6.8},{0,0,1,0,1,0,-1,0,0}},{{-2.9,1,-4},{1.9,1.6,2.9}},{{-7.6,1.4,4},{3,2.4,6.8},{0,0,1,0,1,0,-1,0,0}},{{-2.9,1,4},{1.9,1.6,2.9}},{{-7.6,1.4,12},{3,2.4,6.8},{0,0,1,0,1,0,-1,0,0}},{{-2.9,1,12},{1.9,1.6,2.9}}}, a = {{kind="light",p={0,9.6,-8},r={1,0,0,0,1,0,0,0,1},s={1,1,1}},{kind="light",p={0,9.6,8},r={1,0,0,0,1,0,0,0,1},s={1,1,1}}} },
	SW_Howitzer = { c = {{{4.642,0.803,9.281},{1.2,1.6,16},{0.914,0.035,0.405,0,0.996,-0.087,-0.407,0.08,0.91}},{{4.4,2.35,1.2},{1.8,4.7,4.6}},{{-4.642,0.803,9.281},{1.2,1.6,16},{0.914,-0.035,-0.405,0,0.996,-0.087,0.407,0.08,0.91}},{{-4.4,2.35,1.2},{1.8,4.7,4.6}},{{0,4.6,0.8},{4.6,4.4,7}}} },
	SW_Shells = { c = {{{0,0.38,0},{5,0.56,4.6}},{{0,2.2,0},{5,4.4,4}},{{-5.4,2.2,0.4},{3,4.5,5.6},{0.978,0,0.208,0,1,0,-0.208,0,0.978}}} },
	SW_Flag = { c = {{{0,6,0},{1.4,12,1.4}}} },
	SW_FlagFed = { c = {{{0,6,0},{1.4,12,1.4}}} },
	SW_Banner = { c = {}, a = {{kind="sign",p={0,-12.24,-0.14},r={1,0,0,0,1,0,0,0,1},s={4.6,6.4,0.1}}} },
	SW_Stretcher = { c = {{{0,1,0},{2.9,2,8.6}}} },
	SW_Speaker = { c = {{{0,6,0},{1.2,12,1.2}}}, a = {{kind="sound",p={0,19,0},r={1,0,0,0,1,0,0,0,1},s={1,1,1}}} },
	SW_Refugee = { c = {{{5,1.7,0},{0.4,3.4,12}},{{2.5,6.1,0},{7.359,0.3,12},{0.679,0.734,0,-0.734,0.679,0,0,0,1}},{{-5,1.7,0},{0.4,3.4,12}},{{-2.5,6.1,0},{7.359,0.3,12},{0.679,-0.734,0,0.734,0.679,0,0,0,1}},{{0,2.7,6},{10,5.4,0.4}}} },
	SW_Laundry = { c = {{{9,4,0},{0.6,8,0.6}},{{-9,4,0},{0.6,8,0.6}}} },
	SW_Poster = { c = {{{0,3.6,0},{6,7.2,0.8}}}, a = {{kind="poster",p={0,4.6,-0.16},r={1,0,0,0,1,0,0,0,1},s={3.5,4.7,0.1}}} },
	SW_WarBoard = { c = {{{19,9,0.6},{1,18,1}},{{0,9,0.6},{1,18,1}},{{-19,9,0.6},{1,18,1}},{{0,11.4,0},{41,15.4,0.8}}}, a = {{kind="warmap",p={0,11.4,-0.36},r={1,0,0,0,1,0,0,0,1},s={40.4,14.8,0.1}},{kind="light",p={14,18.6,-3.4},r={1,0,0,0,1,0,0,0,1},s={1,1,1}},{kind="light",p={5,18.6,-3.4},r={1,0,0,0,1,0,0,0,1},s={1,1,1}},{kind="light",p={-5,18.6,-3.4},r={1,0,0,0,1,0,0,0,1},s={1,1,1}},{kind="light",p={-14,18.6,-3.4},r={1,0,0,0,1,0,0,0,1},s={1,1,1}}} },
}
local VAR = {
	Plaster = { M.Plaster, "TLN_WardPlaster" }, Concrete = { M.Concrete, "TLN_WardConcrete" }, Block = { M.Pavement, "TLN_WardBlock" }, Tile = { M.CeramicTiles, "TLN_WardTile" }, Brick = { M.Brick, "TLN_WardBrick" },
	Siding = { M.CorrodedMetal, "TLN_WardSiding" }, Roof = { M.Slate, "TLN_WardRoof" }, Planks = { M.WoodPlanks, "TLN_WardPlanks" }, Wood = { M.Wood, "TLN_WardWood" }, Metal = { M.Metal, "TLN_WardMetal" }, Shutter = { M.DiamondPlate, "TLN_WardShutter" },
	Paint = { M.Metal, "TLN_Paint" }, Panel = { M.CorrodedMetal, "TLN_Panel" },
}
K.SETS = { TLN_Paint = { M.Metal, 137341575987140, 118316117555014, 120094165340313 }, TLN_Panel = { M.CorrodedMetal, 74834015322612, 105329869573906, 104811437140395 } }
function K.ensureVariants()
	local MS = game:GetService("MaterialService")
	for n, v in pairs(K.SETS) do
		local mv = MS:FindFirstChild(n) or Instance.new("MaterialVariant")
		mv.Name, mv.BaseMaterial = n, v[1]
		mv.ColorMap, mv.NormalMap, mv.RoughnessMap = "rbxassetid://" .. v[2], "rbxassetid://" .. v[3], "rbxassetid://" .. v[4]
		mv.StudsPerTile = 8
		mv.Parent = MS
	end
end
-- the outside of a building: B.SKIN picks one per house
K.SKIN = {
	bone = { "Plaster", rgb(178, 168, 148) }, ash = { "Concrete", rgb(136, 134, 128) }, tile = { "Tile", rgb(158, 152, 140) }, sage = { "Tile", rgb(118, 128, 116) },
	brick = { "Brick", rgb(118, 78, 64) }, clay = { "Plaster", rgb(138, 120, 104) }, slate = { "Tile", rgb(98, 104, 110) }, hosp = { "Tile", rgb(180, 182, 174) }, block = { "Block", rgb(140, 138, 130) },
}
-- group -> { set or material, colour, transparency, casts shadow }. The one list for the whole Ward
K.STYLE = {
	Skin = K.SKIN.ash, Core = { "Concrete", rgb(104, 101, 95) }, Scorch = { "Concrete", rgb(58, 53, 49) }, Mud = { M.Mud, rgb(70, 57, 45) }, Kerb = { "Concrete", rgb(142, 140, 132) }, Tactile = { "Concrete", rgb(158, 132, 62) },
	Stone = { M.Slate, rgb(112, 109, 102) }, StoneDark = { M.Slate, rgb(88, 86, 81) }, Moss = { M.Slate, rgb(94, 96, 80) }, LineWhite = { "Plaster", rgb(188, 184, 172), 0, false }, HospGreen = { M.Fabric, rgb(74, 104, 90) }, Sheet = { M.Fabric, rgb(176, 176, 168) },
	Timber = { "Wood", rgb(74, 54, 38) }, Rope = { M.Fabric, rgb(122, 104, 70) }, SteelPile = { "Paint", rgb(66, 58, 53) }, Ofuda = { M.Cardboard, rgb(196, 186, 156), 0, false }, Ink = { M.SmoothPlastic, rgb(20, 14, 14), 0, false }, Plastic = { "Paint", rgb(58, 82, 108) },
	AsphaltOld = { M.Asphalt, rgb(66, 66, 68), 0, false }, AsphaltPatch = { M.Asphalt, rgb(44, 45, 48), 0, false }, Asphalt = { M.Asphalt, rgb(55, 57, 60), 0, false }, Paving = { M.Pavement, rgb(138, 134, 126), 0, false }, PavingB = { M.Pavement, rgb(120, 114, 106), 0, false }, Cast = { M.DiamondPlate, rgb(66, 63, 60), 0, false },
	Water = { M.SmoothPlastic, rgb(9, 9, 11), 0, false }, Ichor = { M.SmoothPlastic, rgb(9, 8, 10), 0, false }, TrainWhite = { "Paint", rgb(168, 168, 162) }, TrainBand = { "Paint", rgb(44, 82, 72) }, Seat = { M.Fabric, rgb(92, 44, 42) }, Gravel = { M.Pebble, rgb(96, 93, 87), 0, false }, Rail2 = { M.CorrodedMetal, rgb(76, 62, 54) }, HullGrey = { "Paint", rgb(110, 114, 116) },
	CPlaster = { "Plaster", rgb(156, 150, 136) }, CBoard = { "Planks", rgb(44, 39, 36) }, CBeam = { "Wood", rgb(50, 40, 33) }, CTile = { "Roof", rgb(66, 68, 73) }, CTileB = { "Roof", rgb(54, 56, 60) }, Char = { M.Wood, rgb(20, 18, 17) }, Bronze = { M.Metal, rgb(70, 88, 76) },
	PostRed = { "Paint", rgb(122, 44, 36) }, BusBlue = { "Paint", rgb(58, 78, 98) }, SignWhite = { "Paint", rgb(176, 174, 164) }, LensR = { M.SmoothPlastic, rgb(74, 18, 16) }, LensY = { M.SmoothPlastic, rgb(92, 66, 18) }, LensG = { M.SmoothPlastic, rgb(18, 60, 46) }, Terracotta = { "Plaster", rgb(132, 78, 56) },
	GasGrey = { "Paint", rgb(124, 128, 130) }, BagA = { M.Fabric, rgb(56, 62, 78) }, BagB = { M.Fabric, rgb(104, 50, 44) }, BagC = { M.Fabric, rgb(98, 94, 76) }, CrateY = { "Paint", rgb(148, 116, 46) }, BikeA = { "Paint", rgb(52, 74, 82) }, PhoneGreen = { "Paint", rgb(50, 90, 68) }, Bark = { M.Wood, rgb(74, 58, 44) }, Splinter = { M.Wood, rgb(158, 128, 86) },
	Plaster = { "Plaster", rgb(178, 170, 152) }, InWall = { "Plaster", rgb(168, 163, 150) }, CeilTile = { "Plaster", rgb(156, 154, 146), 0, false }, InTile = { "Tile", rgb(154, 162, 158) }, FloorTile = { "Tile", rgb(122, 118, 109), 0, false }, Tile = { "Tile", rgb(158, 152, 140) }, Concrete = { "Concrete", rgb(128, 126, 119) },
	Trim = { "Concrete", rgb(146, 143, 134) }, Rubble = { "Concrete", rgb(108, 104, 97) }, Block = { "Block", rgb(136, 134, 126) }, Siding = { "Panel", rgb(156, 148, 130) }, Roof = { "Roof", rgb(66, 69, 75) }, Boards = { "Planks", rgb(112, 88, 60) }, Pallet = { "Planks", rgb(128, 102, 70) }, Wood = { "Wood", rgb(98, 70, 46) }, Brick = { "Brick", rgb(118, 78, 64) },
	Grid = { "Paint", rgb(140, 142, 142), 0, false }, ShelfSteel = { "Paint", rgb(156, 158, 156) }, Steel = { "Paint", rgb(112, 115, 118) }, Rail = { "Paint", rgb(108, 111, 114) }, RailPost = { "Paint", rgb(108, 112, 116) }, Pipe = { "Paint", rgb(104, 106, 104) }, Frame = { "Paint", rgb(96, 102, 107) }, Door = { "Paint", rgb(72, 86, 96) },
	AC = { "Paint", rgb(166, 166, 158) }, ACDark = { "Paint", rgb(38, 38, 40) }, Tank = { "Paint", rgb(142, 146, 150) }, Body = { "Paint", rgb(168, 168, 162) }, SignBox = { "Paint", rgb(58, 58, 62) }, Nosing = { "Paint", rgb(158, 130, 50) }, Accent = { "Paint", rgb(122, 44, 36) }, Accent2 = { "Paint", rgb(38, 78, 62) }, RackBlue = { "Paint", rgb(48, 68, 98) },
	RackOrange = { "Paint", rgb(150, 86, 42) }, Hazard = { "Paint", rgb(162, 128, 44) }, Olive = { "Paint", rgb(54, 58, 44) }, CarPaint = { "Paint", rgb(150, 150, 146) }, Shutter = { "Shutter", rgb(122, 126, 128) }, RustDeep = { M.CorrodedMetal, rgb(68, 48, 39) }, Dark = { M.Metal, rgb(28, 28, 30), 0, false }, CarDark = { M.Rubber, rgb(28, 28, 30) }, Wire = { M.Rubber, rgb(20, 20, 20), 0, false },
	Rubber = { M.Rubber, rgb(38, 38, 40), 0, false }, Chrome = { M.Metal, rgb(142, 144, 148) }, Carton = { M.Cardboard, rgb(142, 114, 80) }, GoodsPale = { M.Cardboard, rgb(174, 166, 146), 0, false }, GoodsBlue = { M.Cardboard, rgb(66, 86, 116), 0, false }, GoodsRed = { M.Cardboard, rgb(130, 58, 48), 0, false }, GoodsGreen = { M.Cardboard, rgb(76, 102, 68), 0, false },
	Paper = { M.Cardboard, rgb(184, 178, 162), 0, false }, Mattress = { M.Fabric, rgb(164, 160, 150) }, Blanket = { M.Fabric, rgb(82, 92, 104) }, Curtain = { M.Fabric, rgb(146, 134, 108) }, Cushion = { M.Leather, rgb(84, 50, 44) }, Carpet = { M.Carpet, rgb(92, 50, 46), 0, false }, Cloth = { M.Fabric, rgb(66, 74, 84) }, Leafs = { M.Fabric, rgb(66, 78, 48), 0, false }, Leaves = { M.LeafyGrass, rgb(74, 84, 54) },
	Glass = { M.Glass, rgb(112, 132, 138), 0.5, false }, CarGlass = { M.Glass, rgb(24, 30, 34), 0.08 }, LampOff = { M.SmoothPlastic, rgb(150, 149, 140), 0, false }, Lamp = { M.SmoothPlastic, rgb(214, 206, 184), 0, false }, LampFace = { M.SmoothPlastic, rgb(206, 196, 168), 0, false }, SignFace = { "Paint", rgb(176, 172, 158), 0, false }, SignGreen = { "Paint", rgb(28, 74, 56) },
	Reflector = { M.SmoothPlastic, rgb(150, 98, 34), 0, false }, TailRed = { M.SmoothPlastic, rgb(96, 24, 20) }, Tatami = { M.Fabric, rgb(128, 120, 84), 0, false }, Canvas = { M.Fabric, rgb(80, 86, 62) }, CanvasPale = { M.Fabric, rgb(146, 136, 112) },
	Flag = { M.Fabric, rgb(186, 180, 166) }, FlagMark = { M.Fabric, rgb(112, 30, 32) }, FlagNavy = { M.Fabric, rgb(30, 38, 62) }, FlagSilver = { M.Fabric, rgb(160, 164, 168) }, FlagGold = { M.Fabric, rgb(150, 120, 58) }, Brass = { M.Metal, rgb(128, 104, 58) }, Shell = { "Paint", rgb(78, 84, 58) }, MapTop = { M.Cardboard, rgb(150, 138, 108) }, MapSea = { M.Cardboard, rgb(88, 104, 110) }, MarkRed = { "Paint", rgb(122, 40, 34) }, MarkBlue = { "Paint", rgb(48, 68, 98) }, Wound = { M.Fabric, rgb(24, 12, 14) }, Gun = { M.Metal, rgb(38, 38, 40) }, Candle = { M.SmoothPlastic, rgb(178, 170, 150) }, Flower = { M.Fabric, rgb(168, 158, 150) }, Photo = { M.SmoothPlastic, rgb(54, 52, 49) },
	-- names only the older Ward models use
	MapleGold = { M.LeafyGrass, rgb(116, 100, 62) }, MapleOrange = { M.LeafyGrass, rgb(112, 82, 54) }, MapleRed = { M.LeafyGrass, rgb(92, 60, 48) }, Blossom = { M.LeafyGrass, rgb(112, 98, 88) },
	Lit = { M.Fabric, rgb(120, 104, 78), 0, false }, Panel = { M.Glass, rgb(124, 134, 138), 0.3, false }, SignEdge = { "Paint", rgb(84, 96, 100) }, Lights = { "Paint", rgb(96, 78, 108) }, Lantern = { M.Fabric, rgb(128, 48, 38) }, Interior = { M.SmoothPlastic, rgb(40, 36, 40) }, Floor = { M.Carpet, rgb(62, 50, 58), 0, false }, Ceiling = { M.SmoothPlastic, rgb(34, 34, 36), 0, false },
	Counter = { "Paint", rgb(72, 72, 82) }, Side = { "Paint", rgb(122, 48, 48) }, CtrlPanel = { "Paint", rgb(38, 38, 42) }, Ball = { M.SmoothPlastic, rgb(120, 38, 34) }, Buttons = { M.SmoothPlastic, rgb(150, 120, 60) }, Bezel = { M.SmoothPlastic, rgb(24, 24, 26) }, Marquee = { "Paint", rgb(150, 110, 70) }, Prize = { M.Fabric, rgb(150, 112, 118) }, Grate = { M.DiamondPlate, rgb(84, 84, 86) }, Shoji = { M.Cardboard, rgb(178, 168, 144) },
	Sand = { M.Fabric, rgb(100, 93, 78) }, Orange = { M.Rubber, rgb(146, 74, 40) }, White = { "Paint", rgb(164, 160, 150) }, Yellow = { "Paint", rgb(150, 122, 52) }, Red = { "Paint", rgb(116, 48, 42) }, Black = { M.Rubber, rgb(30, 30, 32) }, Metal = { "Paint", rgb(102, 104, 106) }, WoodCrate = { "Planks", rgb(110, 86, 60) }, WoodPale = { "Planks", rgb(136, 114, 84) }, Stencil = { M.SmoothPlastic, rgb(44, 42, 38), 0, false }, Wire = { M.Metal, rgb(104, 104, 102) }, VMBody = { "Paint", rgb(126, 46, 40) }, VMDark = { "Paint", rgb(42, 44, 48) }, VMLit = { M.SmoothPlastic, rgb(168, 164, 150), 0, false }, VMWhite = { "Paint", rgb(170, 168, 160) }, Button = { M.SmoothPlastic, rgb(120, 118, 108), 0, false }, CanA = { "Paint", rgb(116, 44, 38) }, CanB = { "Paint", rgb(48, 70, 96) }, CanC = { "Paint", rgb(58, 88, 62) }, CanD = { "Paint", rgb(150, 126, 58) }, CanE = { "Paint", rgb(150, 150, 144) },
	Insulator = { M.SmoothPlastic, rgb(156, 156, 150) }, Screen = { M.SmoothPlastic, rgb(14, 14, 17) },
}
function K.dress(mp, st)
	local v = type(st[1]) == "string" and VAR[st[1]]
	if v then mp.Material, mp.MaterialVariant = v[1], v[2] else mp.Material, mp.MaterialVariant = st[1], "" end
	mp.Color, mp.Transparency, mp.CastShadow = st[2], st[3] or 0, st[4] ~= false
end
local function groupOf(n) return K.STYLE[n] and n or (n:gsub("%d+$", "")) end
-- o.skin = name in K.SKIN for the big walls of an older house, o.keep = groups that keep their own look
K.WALLS = { Plaster = true, Tile = true, Brick = true, Concrete = true, Siding = true, Block = true }
function K.unify(m, o)
	o = o or {}
	local skin, n = o.skin and K.SKIN[o.skin], 0
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("MeshPart") and d.Transparency < 1 and not d:FindFirstChildOfClass("SurfaceAppearance") and d.TextureID == "" then
			local g = groupOf(d.Name)
			local st = K.STYLE[g]
			if st and not (o.keep and o.keep[g]) then
				if skin and o.walls and o.walls[g] then st = skin end
				K.dress(d, st)
				n += 1
			elseif d.Material == M.Neon then d.Material = M.SmoothPlastic d.Color = d.Color:Lerp(rgb(110, 106, 98), 0.6) end
		elseif d:IsA("BasePart") and d.Material == M.Neon and d.Transparency < 1 then d.Material = M.SmoothPlastic end
	end
	return n
end
local ID = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
local function cf(p, r) r = r or ID return CFrame.new(p[1], p[2], p[3], r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9]) end
local SMALL = { TF = true, TS = true, TD = true }
function K.loadPack(pk)
	local f = SS:FindFirstChild("TownTemplates") or Instance.new("Folder")
	f.Name, f.Parent = "TownTemplates", SS
	local def = K.PACKS[pk]
	local loaded = InsertService:LoadAssetVersion(InsertService:GetLatestAssetVersionAsync(def.id))
	local marks, by, lost = {}, {}, {}
	for _, d in ipairs(loaded:GetDescendants()) do
		if d:IsA("MeshPart") then
			local n = d.Name:gsub("%.%d+$", "")
			local mk = n:match("_(Mark%a+)$")
			if mk ~= "MarkO" and mk ~= "MarkUp" and mk ~= "MarkFwd" then mk = nil end
			if mk then marks[mk] = d else
				local best
				for _, p in ipairs(def.pieces) do if n:sub(1, #p + 1) == p .. "_" and (not best or #p > #best) then best = p end end
				if best then by[best] = by[best] or {} table.insert(by[best], { d, n:sub(#best + 2) }) else table.insert(lost, n) end
			end
		end
	end
	assert(marks.MarkO and marks.MarkUp and marks.MarkFwd, pk .. ": markers missing")
	local o = marks.MarkO.Position
	local up, fwd = marks.MarkUp.Position - o, marks.MarkFwd.Position - o
	local scale = up.Magnitude / 10
	local frame = CFrame.fromMatrix(o, up.Unit:Cross(-fwd.Unit), up.Unit, -fwd.Unit)
	local made, unstyled = 0, {}
	for name, list in pairs(by) do
		local model = Instance.new("Model")
		model.Name = name
		local root = Instance.new("Part")
		root.Name, root.Size, root.Transparency, root.Anchored = "Root", Vector3.new(0.2, 0.2, 0.2), 1, true
		root.CanCollide, root.CanQuery, root.CanTouch, root.CastShadow = false, false, false, false
		root.CFrame = CFrame.new()
		root.Parent = model
		local vis = Instance.new("Folder")
		vis.Name, vis.Parent = "Visual", model
		for _, x in ipairs(list) do
			local mp, g = x[1], groupOf(x[2])
			local rel = frame:ToObjectSpace(mp.CFrame)
			if math.abs(scale - 1) > 1e-3 then mp.Size /= scale rel = CFrame.new(rel.Position / scale) * rel.Rotation end
			mp.CFrame, mp.PivotOffset, mp.Name, mp.Anchored = rel, CFrame.new(), g, true
			mp.CanCollide, mp.CanQuery, mp.CanTouch = false, false, false
			mp.RenderFidelity, mp.CollisionFidelity, mp.DoubleSided = Enum.RenderFidelity.Automatic, Enum.CollisionFidelity.Box, false
			if K.STYLE[g] then K.dress(mp, K.STYLE[g]) else unstyled[g] = true end
			if SMALL[name:sub(1, 2)] then mp.CastShadow = mp.CastShadow and mp.Size.Magnitude > 5 end
			mp.Parent = vis
		end
		local d = K.DATA[name]
		for _, c in ipairs(d.c) do
			local p = Instance.new("Part")
			p.Name, p.Size, p.CFrame, p.Transparency, p.Anchored = "Collider", Vector3.new(c[2][1], c[2][2], c[2][3]), cf(c[1], c[3]), 1, true
			p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Material = true, true, false, false, M.Concrete
			p.Parent = model
		end
		for i, a in ipairs(d.a or {}) do
			local at = Instance.new("Attachment")
			at.Name, at.CFrame = a.kind .. "_" .. i, cf(a.p, a.r)
			at:SetAttribute("Kind", a.kind) at:SetAttribute("Size", Vector3.new(a.s[1], a.s[2], a.s[3])) at:SetAttribute("Id", a.id)
			at.Parent = root
		end
		model.PrimaryPart = root
		local old = f:FindFirstChild(name)
		if old then old:Destroy() end
		model.Parent = f
		made += 1
	end
	loaded:Destroy()
	local u = {}
	for g in pairs(unstyled) do table.insert(u, g) end
	return ("%s: %d pieces, scale %.3f%s%s"):format(pk, made, scale, #u > 0 and ("  UNSTYLED " .. table.concat(u, ",")) or "", #lost > 0 and ("  LOST " .. table.concat(lost, ",", 1, math.min(5, #lost))) or "")
end
function K.buildAll(only)
	K.ensureVariants()
	local out = {}
	for pk in pairs(K.PACKS) do
		if not only or only[pk] then
			local ok, res = pcall(K.loadPack, pk)
			table.insert(out, ok and res or ("ERR " .. pk .. " " .. tostring(res)))
			task.wait()
		end
	end
	table.sort(out)
	return table.concat(out, "\n")
end
return K
