---
source: https://wiki.polycount.com/wiki/Level_Design
revision: 9033
revision_date: 2026-08-11T19:43:56Z
license: CC BY-SA 3.0 (https://creativecommons.org/licenses/by-sa/3.0/)
authors: Polycount wiki contributors (page history: https://wiki.polycount.com/wiki/Level_Design?action=history)
changes: converted from MediaWiki markup to Markdown with pandoc; templates dropped; images downscaled
---

# Level Design

All about the design of gameplay spaces. These are usually called levels, sometimes stages.

## Level Design Tutorials

- [Level Design - Tutorials List](https://www.worldofleveldesign.com/tutorials.php) from World Of Level Design by Alex Galuzin.
- [Level Design in The Last of Us](https://web.archive.org/web/20170326043103/http://www.mapcore.org/articles/development/level-design-in-the-last-of-us-part-one-r46) by *[François "Furyo" Roughol](https://www.froughol.com)*, a three-part series by a Senior Level Designer, analyzing Naughty Dog's level design in The Last of Us.
- [Designing Action: Defining the Encounter in Games](http://www.curiousconstructs.com/projects/level-design-concepts/) by *[Nathan Cheever](http://www.curiousconstructs.com/about/)*, an excellent dissection of how successful game levels are designed and made. Recommended!
- [Level design process](https://web.archive.org/web/20161015230055/http://www.bendarling.net/index.php?page=levels) by *Benjamin Darling*
- [GDC 2011 Transcript: Motivating Players in Open World Games](http://blog.joelburgess.com/2011/03/gdc-2011-transcript-motivating-players.html#more) by *Joel Burgess*
- [GDC 2008: Level Design Challenges in Crysis: The Long Journey to Open Worlds](http://www.crytek.com/cryengine/presentations/Level-Design-Challenges-in-Crysis-The-Long-Journey-to-Open-Worlds) by *Sten Huebler*, Lead Designer, Crytek
- [Applying the Elements of Design and Principles of Design in Level Art](http://www.gamasutra.com/blogs/JeremyPrice/20110318/7258/Applying_the_Elements_of_Design_and_Principles_of_Design_in_Level_Art.php) by *Jeremy Price*
- [Gears Of War Multiplayer Map Theory](http://forums.epicgames.com/showthread.php?t=583689) by *Lee Perry*
- [GDC 2010: “What Happened Here?” – Environmental Storytelling](http://www.worch.com/2010/03/11/gdc-2010/) by *Harvey Smith* and *Matthias Worch*
- [Architecture: Form, Space, and Order](http://www.amazon.com/Architecture-Space-Francis-D-K-Ching/dp/0471286168) (\$) by *Francis D.K. Ching*
- [Level Design Help Files](http://forums.mapcore.net/viewtopic.php?f=57&t=3913), a collection of help sites for level design themed files - from the *[MapCore](http://forums.mapcore.net)* forums
- [How To Develop A Map That Works](http://developer.valvesoftware.com/wiki/How_To_Develop_A_Map_That_Works) - from *The Valve Developer Community*
- [Map Planning](http://wiki.beyondunreal.com/Legacy:Map_Planning) - from the *Unreal Wiki*
- [Ben's Small Bible of Realistic Multiplayer Level Design](http://www.benb-design.net/article02/benssmallbible_1.htm) ([PDF](http://www.farcry2.cz/czech_menu/ke_stazeni/mapy-download/Benova-bible-mapy.pdf) which may be older) by *[Benjamin Bauer](http://www.benb-design.net/)*
- [What Is Level Design?](http://www.interlopers.net/articles/what-is-level-design) - by *Sérgio Duarte*
- [Level Design: Concept, Theory, and Practice](http://www.amazon.com/Level-Design-Concept-Theory-Practice/dp/1568813384) (\$) - by *Rudolf Kremers* (free preview: [Chapter 7 - Reward Systems](http://www.rudolfkremers.com/Blog/?p=69))
- [The Hows and Whys of Level Design](http://www.hourences.com/book/bookgameplay.htm) (\$) - by *Sjoerd 'hourences' De Jong* ([reviewed here](http://www.interlopers.net/articles/level-design-book-review))
- [Maintaining the suspension of disbelief...](http://boards.polycount.net/showthread.php?t=51254) Polycount forum thread. Discussion about the importance of using imperfection to create believable worlds.
- [Level Design Video Tutorials](http://www.3dbuzz.com/vbforum/sv_videonav.php?fid=836eb5e382b5d9f430df48883fca918e) - from *[3DBuzz](http://www.3dbuzz.com)*. A ton of useful tutorials and design tips about creating levels.

## Level Design Resources

- [Level Design Reference Database](http://level-design.org/referencedb/), a searchable collection of game screenshots with assigned tags that describe the images’ content.
- [World of Level Design.com](http://www.worldofleveldesign.com/about.php), a website/blog about game environment art and game level design for first person shooters.
- [Dave's Mapper](http://davesmapper.com), an automatic mapping tool by *[David Millar](http://www.thegriddle.net/)*
- [Unreal Engine 3 tutorials, game industry articles, level design/art/technical tutorials](http://www.hourences.com/book/tutorialsindex.htm) - by *[Sjoerd 'hourences' De Jong](http://www.hourences.com)*. A ton of tutorials and articles about designing levels with the Unreal Technology.
- [LEVEL-DESIGN.org](http://level-design.org) - by *['seir'](http://www.polycount.com/forum/member.php?u=30493)*. Information related to level art and design; for mappers, level designers, environment artists, and any kind of world designer.
- [MapCore](http://www.mapcore.org/), a forum and community devoted to modding, level design, modeling, concept art, and programming.

## Units and Scale

The units and scale you use is very important. [Modular](https://wiki.polycount.com/wiki/%3ACategory%3AEnvironmentModularity) meshes should be built to snap to a unit-based grid, and physics calculations depend on certain scales. Fortunately, game editors usually have a scale setting you can use on import to convert from 3d modeler scale into proper game engine scale.

- [Unreal Engine 4 - External Content Development Standards](https://docs.unrealengine.com/latest/INT/Engine/Content/ContentStandards/index.html) - units and scale for UE4. (1 unit = 1 cm)
- [UDN: Unreal Units](http://udn.epicgames.com/Three/UnrealUnits.html) - what units and scale to use for scenes in Unreal Engine. (Gears of War: 2 units = 1 inch, Unreal Tournament: 1 unit = 2 cm)
- [CryENGINE SDK: Measurement Reference](http://freesdk.crydev.net/display/SDKDOC3/Measurement+Reference) - what units and scale to use for scenes in [CryEngine](https://wiki.polycount.com/wiki/CryEngine). (Crysis: 1 unit = 1 meter)
- [Unity: Import Settings for Meshes](http://docs.unity3d.com/Documentation/Components/FBXImporter-Model.html) - what units and scale to use for scenes in Unity. (Unity physics: 1 unit = 1 meter)

## More Information

- [:Category:GameDesign](https://wiki.polycount.com/wiki/%3ACategory%3AGameDesign): creating the overall player experience in the game.
- [:Category:EnvironmentModularity](https://wiki.polycount.com/wiki/%3ACategory%3AEnvironmentModularity): techniques for creating reusable environment meshes.

[Category:Discipline](https://wiki.polycount.com/wiki/Category%3ADiscipline)
