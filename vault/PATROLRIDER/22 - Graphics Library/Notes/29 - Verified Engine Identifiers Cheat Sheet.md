---
tags: [graphics, reference, api, verification]
source-types: [type-definitions, official-docs]
licence: own compilation; identifiers from tools/types/globalTypes.d.luau and the Roblox API reference (CC BY 4.0)
---
# 29 — Verified engine identifiers (graphics) — cheat sheet

> Every identifier below was grepped in `tools/types/globalTypes.d.luau` on 2026-12-21. "Script write"
> comes from the cloned API reference (creator-docs commit `ee698cc`). Items marked **UNVERIFIED** exist
> in the type file but are undocumented, or their runtime behaviour was not confirmed.

## Lighting and sky

| Class | Members |
|---|---|
| `Lighting` | `Ambient`, `AmbientOcclusionIntensity` (UNVERIFIED, undocumented), `Brightness`, `ClockTime`, `ColorShift_Bottom`, `ColorShift_Top`, `EnvironmentDiffuseScale`, `EnvironmentSpecularScale`, `ExposureCompensation`, `FogColor`/`FogEnd`/`FogStart` (ignored with Atmosphere), `GeographicLatitude`, `GlobalShadows`, `LightAttenuationMode` (`Legacy`/`Realistic`, UNVERIFIED), `LightingStyle` (`Realistic`/`Soft`; set in project file), `OutdoorAmbient`, `PrioritizeLightingQuality`, `ShadowSoftness`, `TimeOfDay`. **Not** `Technology` (deprecated, script-inaccessible). |
| `Atmosphere` | `Color`, `Decay`, `Density`, `Glare`, `Haze`, `Offset`, `StartDistance` |
| `Sky` | `CelestialBodiesShown`, `MoonAngularSize`, `MoonTextureId`/`MoonTextureContent`, `SkyboxBk/Dn/Ft/Lf/Rt/Up` + `Skybox{Back,Down,Front,Left,Right,Up}Content`, `SkyboxOrientation`, `StarCount`, `SunAngularSize`, `SunTextureId`/`SunTextureContent` |
| `Clouds` (parent: `Workspace.Terrain`) | `Color`, `Cover`, `Density`, `Enabled` |
| `Workspace` | `GlobalWind`, `StreamingEnabled`, `StreamingMinRadius`, `StreamingTargetRadius`, `StreamingIntegrityMode`, `PredictiveStreamingMode` (`Default`/`Disabled`/`Enabled`), `StreamOutBehavior` |

## Post effects (all have `Enabled`)

`BloomEffect{Intensity, Size, Threshold}` · `ColorCorrectionEffect{Brightness, Contrast, Saturation,
TintColor, ColorLutContent?, ColorLutIntensity?}` (LUT fields UNVERIFIED) ·
`ColorGradingEffect{TonemapperPreset}` (`Enum.TonemapperPreset.Default|Retro`) ·
`SunRaysEffect{Intensity, Spread}` · `DepthOfFieldEffect{FarIntensity, FocusDistance, InFocusRadius,
NearIntensity}` · `BlurEffect{Size}`.

## Lights

`Light{Brightness, Color, Enabled, Shadows}` · `PointLight{Range}` · `SpotLight{Angle, Face, Range}` ·
`SurfaceLight{Angle, Face, Range}`.

## Materials and textures

| Class | Members (script write) |
|---|---|
| `BasePart` | `Material`, `MaterialVariant` (string), `Color`, `Reflectance` (material-dependent), `Transparency`, `CastShadow`, `LocalTransparencyModifier` |
| `MaterialVariant` | `BaseMaterial` (Plugin), `ColorMap`/`ColorMapContent`, `NormalMap*`, `RoughnessMap*`, `MetalnessMap*` (all Plugin), `EmissiveMaskContent`, `EmissiveStrength`, `EmissiveTint`, `StudsPerTile` (scriptable), `MaterialPattern` (`Regular`/`Organic`), `AlphaMode`, `CustomPhysicalProperties` |
| `MaterialService` | `SetBaseMaterialOverride(material, name)`, `GetBaseMaterialOverride`, `GetMaterialVariant` (scriptable); `Use2022Materials` (RobloxScript) |
| `SurfaceAppearance` | `AlphaMode` (`Opaque`/`Overlay`/`Transparency`/`TintMask`), `Color` (scriptable), `ColorMap*`/`NormalMap*`/`RoughnessMap*`/`MetalnessMap*` (Plugin write), `EmissiveMaskContent`, `EmissiveStrength`, `EmissiveTint`, `ResampleMode`, `TexturePack*` |
| `Decal` | `Texture`/`TextureContent` (accepts EditableImage), `Color3`, `Transparency`, `ZIndex`, `Face`, `ColorMapContent`, `NormalMapContent`, `RoughnessMapContent`, `MetalnessMapContent`, `EmissiveMaskContent`, `EmissiveStrength`, `EmissiveTint`, `UVOffset`, `UVScale`, `Rotation`, `ResampleMode` |
| `Texture` (extends Decal) | `StudsPerTileU/V`, `OffsetStudsU/V` |
| `MeshPart` | `MeshId`/`MeshContent` (not script-writable), `TextureID`/`TextureContent` (accepts EditableImage), `RenderFidelity` (`Automatic`/`Performance`/`Precise`), `DoubleSided`, `CollisionFidelity` (`Box`/`Default`/`Hull`/`PreciseConvexDecomposition`/`Tunable`) |
| `Terrain` | `Decoration`, `GrassLength`, `WaterColor`, `WaterReflectance`, `WaterTransparency`, `WaterWaveSize`, `WaterWaveSpeed`, `SetMaterialColor` |

## VFX

`ParticleEmitter` (`Shape` `Box|Cylinder|Disc|Sphere`; `ShapeInOut` `InAndOut|Inward|Outward`;
`ShapeStyle` `Surface|Volume`; `Orientation` `FacingCamera|FacingCameraWorldUp|VelocityParallel|
VelocityPerpendicular`; `FlipbookLayout` `None|Grid2x2|Grid4x4|Grid8x8|Custom`; `FlipbookMode`
`Loop|OneShot|PingPong|Random`; plus `Squash`, `Drag`, `VelocityInheritance`, `TimeScale`, `ZOffset`,
`LightEmission`, `LightInfluence`, `Brightness`) · `Beam` (`TextureMode` `Static|Stretch|Wrap`,
`FaceCamera`, `Segments`, `CurveSize0/1`, `Width0/1`, `LightEmission`, `LightInfluence`, `Brightness`) ·
`Trail` (`Lifetime`, `MinLength`, `MaxLength`, `WidthScale`, `FaceCamera`, …).

## Models, streaming, procedural

`Model.LevelOfDetail` (`Automatic|Disabled|SLIM|StreamingMesh`) · `Model.ModelStreamingMode`
(`Atomic|Default|Nonatomic|Persistent|PersistentPerPlayer`) · `Player.FrustumStreaming`
(`Default|Disabled|Automatic|Enabled`) · `ProceduralModel` (class exists) ·
`GeometryService:SweepPartAsync(part, cframes, options?)` (beta feature per docs; UNVERIFIED live),
`UnionAsync`, `SubtractAsync`, `CreateBasicMeshPart`, `BakeToMeshAsync` ·
`AssetService:CreateEditableImage(options?)`, `CreateEditableMesh`, `CreateMeshPartAsync`,
`CreateDataModelContentAsync` · `EditableImage:WritePixelsBuffer`, `DrawRectangle`, … ·
`Content.fromObject`.

## UI

`SurfaceGui{Face, SizingMode, PixelsPerStud, LightInfluence, Brightness, MaxDistance, AlwaysOnTop}` ·
`BillboardGui{Size, LightInfluence, Brightness, MaxDistance, AlwaysOnTop}` · `Font.fromName(name,
weight?, style?)` · families: `HighwayGothic`, `Michroma`, `Sarpanch`, `Zekton`, `RobotoMono`,
`BuilderSans`, `BuilderMono` (research/05 §11.3).

## Camera

`Camera.FieldOfView`, `FieldOfViewMode` (`Diagonal|MaxAxis|Vertical`), `DiagonalFieldOfView`,
`MaxAxisFieldOfView`, `NearPlaneZ`.

## Not found / do not use

`Lighting.Technology` (deprecated), `Workspace.EnableSLIMAvatars` (mentioned in docs, **not in our type
file** — don't use until the types are updated), `Enum.Font.Gotham*` families (substituted).
