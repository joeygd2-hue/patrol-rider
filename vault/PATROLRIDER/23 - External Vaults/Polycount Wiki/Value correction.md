---
source: https://wiki.polycount.com/wiki/Value_correction
revision: 6966
revision_date: 2015-11-06T13:21:36Z
license: CC BY-SA 3.0 (https://creativecommons.org/licenses/by-sa/3.0/)
authors: Polycount wiki contributors (page history: https://wiki.polycount.com/wiki/Value_correction?action=history)
changes: converted from MediaWiki markup to Markdown with pandoc; templates dropped; images downscaled
---

# Value correction

\_\_NOTOC\_\_

# Value Correction

Value correction is a texturing method that allows you to remove problems in value variation from a source image. This is a common problem when trying to create tiling textures, and is often due to uneven lighting in the source image.

## Lab Color Technique

The following Photoshop technique will help you remove value variation but retain the hue variation.

<table>
<tbody>
<tr class="odd">
<td><p>Step 1: Here is a common source image, which looks ripe for usage as a texture!</p></td>
</tr>
<tr class="even">
<td><figure>
<img src="images/Value_correction_step1.jpg" title="value_correction_step1.jpg" />
<figcaption>value_correction_step1.jpg</figcaption>
</figure></td>
</tr>
<tr class="odd">
<td><p>Image from <a href="http://www.cgtextures.com">1</a></p></td>
</tr>
</tbody>
</table>

<table>
<tbody>
<tr class="odd">
<td><p>Step 2: Using Filter -&gt; Other -&gt; Offset reveals that there is uneven lighting in this image, making it difficult to tile. How unfortunate!</p></td>
</tr>
<tr class="even">
<td><figure>
<img src="images/Value_correction_step2.jpg" title="value_correction_step2.jpg" />
<figcaption>value_correction_step2.jpg</figcaption>
</figure></td>
</tr>
<tr class="odd">
<td><p>Image by <a href="http://www.carlosmontero.com">Carlos 'cman2k' Montero</a></p></td>
</tr>
</tbody>
</table>

<table>
<tbody>
<tr class="odd">
<td><p>Step 3: Go to Image -&gt; Mode -&gt; Lab Color. In your channels, notice that you now have a LIGHTNESS channel. select that channel and notice how you can see clearly how much value variation exists!</p></td>
</tr>
<tr class="even">
<td><figure>
<img src="images/Value_correction_step3.jpg" title="value_correction_step3.jpg" />
<figcaption>value_correction_step3.jpg</figcaption>
</figure></td>
</tr>
<tr class="odd">
<td><p>Image by <a href="http://www.carlosmontero.com">Carlos 'cman2k' Montero</a></p></td>
</tr>
</tbody>
</table>

<table>
<tbody>
<tr class="odd">
<td><p>Step 4:Go to Filters -&gt; Other -&gt; High Pass and vary the amount until most of the lighting variation is gone. In addition, you can use dodge and burn in this mode to try and hand-fix value variation problems and try to get things as even as possible.</p></td>
</tr>
<tr class="even">
<td><figure>
<img src="images/Value_correction_step4.jpg" title="value_correction_step4.jpg" />
<figcaption>value_correction_step4.jpg</figcaption>
</figure></td>
</tr>
<tr class="odd">
<td><p>Image by <a href="http://www.carlosmontero.com">Carlos 'cman2k' Montero</a></p></td>
</tr>
</tbody>
</table>

<table>
<tbody>
<tr class="odd">
<td><p>Step 5: Notice that much of your Value variation is now gone!</p></td>
</tr>
<tr class="even">
<td><figure>
<img src="images/Value_correction_step5.jpg" title="value_correction_step5.jpg" />
<figcaption>value_correction_step5.jpg</figcaption>
</figure></td>
</tr>
<tr class="odd">
<td><p>Image by <a href="http://www.carlosmontero.com">Carlos 'cman2k' Montero</a></p></td>
</tr>
</tbody>
</table>

<table>
<tbody>
<tr class="odd">
<td><p>Step 6:Some standard clone-brushing helps you create a tiling texture like you normally would.</p></td>
</tr>
<tr class="even">
<td><figure>
<img src="images/Value_correction_step6.jpg" title="value_correction_step6.jpg" />
<figcaption>value_correction_step6.jpg</figcaption>
</figure></td>
</tr>
<tr class="odd">
<td><p>Image by <a href="http://www.carlosmontero.com">Carlos 'cman2k' Montero</a></p></td>
</tr>
</tbody>
</table>

<table>
<tbody>
<tr class="odd">
<td><p>Step 7: Using Levels and Offset again shows that you have a wonderful tiling texture with very little tiling problems. As a happy side-effect, this technique also has a habit of subduing lighting information (shadows &amp; highlights) which is great for dynamic lighting with normal maps and specular in most engines.</p></td>
</tr>
<tr class="even">
<td><figure>
<img src="images/Value_correction_step7.jpg" title="value_correction_step7.jpg" />
<figcaption>value_correction_step7.jpg</figcaption>
</figure></td>
</tr>
<tr class="odd">
<td><p>Image by <a href="http://www.carlosmontero.com">Carlos 'cman2k' Montero</a></p></td>
</tr>
</tbody>
</table>

Note: This is useful for removing contrast, but some of that contrast is good to have and you may not want to remove it all. Experiment with keeping a copy of image that hasn't been equalized in this way, and masking contrast back in only where you want it. For instance, you could make a value-equalized version and paint it in only over the seams you are trying to remove.

Original thread: <http://www.polycount.com/forum/showthread.php?p=1169603#post1169603>

------------------------------------------------------------------------

[Category:TextureTechnique](https://wiki.polycount.com/wiki/Category%3ATextureTechnique)
