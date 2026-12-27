"use strict";

// Renders curved health & armor overlay elements on the back side of every visible character:
//   - Optional SVG Health & Armor bars (used when native world-space actor bars are disabled):
//       * Inner arc: Health bar (full curve) with deeper-colored layered backing when > capacity.
//       * Outer arc: Head Armor (top half), gap, Body Armor (bottom half).
//   - Nine Lives icon anchored at the base of the Health bar (until triggered).
//   - Curved Injury & Bleeding icon column placed between the Health bar and the character,
//     following the exact bar curvature (toggleable in mod settings).
//   - Curved Status Effects icon column placed on the outside of the Armor bar, following the
//     exact bar curvature (toggleable in mod settings).
//   - Optional Turn Order Number above the bars (toggleable via settings or HUD button).
//   - Zero-lag camera pan & zoom: fixed 260x260 local space centered at (130, 130) scaled &
//     positioned purely via GPU translate3d() + scale(), with zero DOM/SVG rebuilds on pan/zoom.
var QoL_MoraleBars = function( _onRequestSync )
{
	this.mContainer = null;
	this.mOnRequestSync = (typeof _onRequestSync === 'function') ? _onRequestSync : null;
	this.mItems = {};
	this.mItemCount = 0;
	this.mSyncRequested = false;
	this.mCachedCenterX = 0;
	this.mCachedCenterY = 0;
	this.mCam = {
		camX: 0,
		camY: 0,
		zoom: 1.0,
		level: 0,
		uiScale: 1.0,
		offsetY: 28.0,
		turnFontScale: 0.8
	};
	this.mResizeHandler = null;
};

QoL_MoraleBars.SVG_NS = 'http://www.w3.org/2000/svg';
QoL_MoraleBars.ARC_BOX_WORLD = 96.0;
QoL_MoraleBars.CANVAS_SIZE = 260;    // Generous 260x260 local canvas centered at (130,130) for wide offsets, long bars, and curved effect columns
QoL_MoraleBars.CENTER = 130.0;
QoL_MoraleBars.TURN_GLYPH_H = 93.5;
QoL_MoraleBars.STROKE_W = 4.8;
QoL_MoraleBars.ARMOR_SHIFT = 8.4;

// Tight vector silhouettes of Battle Brothers' native morale flags in actor world coordinates
// (X right, Y screen-down from tile center, unflipped / facingRight). Used as an SVG <mask>
// cutout on the curved bars & turn-order dot so the game's real native morale flag always shows
// through cleanly over the bars without depending on entity_icons.png atlas coordinates.
QoL_MoraleBars.MORALE_MASK_PATHS = {
	icon_confident: 'M-17.8,-24.5L-43.8,-20.0L-45.8,-17.0L-47.8,-14.0L-49.8,-11.0L-50.8,-8.0L-52.8,-5.0L-52.8,-2.0L-52.8,1.0L-48.8,4.0L-43.8,7.0L-33.8,10.0L-30.8,13.0L-29.8,16.5L-23.2,16.5L-21.2,13.0L-21.2,10.0L-20.2,7.0L-19.2,4.0L-16.2,1.0L-15.2,-2.0L-15.2,-5.0L-14.2,-8.0L-13.2,-11.0L-12.2,-14.0L-11.2,-17.0L-10.2,-20.0L-10.2,-24.5Z',
	icon_confident_orcs: 'M-40.8,-26.5L-42.8,-22.0L-42.8,-19.0L-46.8,-16.0L-48.8,-13.0L-49.8,-10.0L-50.8,-7.0L-52.8,-4.0L-52.8,-1.0L-50.8,2.0L-46.8,5.0L-32.8,8.0L-30.8,11.0L-27.8,14.0L-26.8,17.5L-20.2,17.5L-18.2,14.0L-18.2,11.0L-17.2,8.0L-16.2,5.0L-15.2,2.0L-12.2,-1.0L-12.2,-4.0L-12.2,-7.0L-11.2,-10.0L-10.2,-13.0L-9.2,-16.0L-8.2,-19.0L-6.2,-22.0L-6.2,-26.5Z',
	icon_confident_undead: 'M-40.8,-26.5L-42.8,-22.0L-42.8,-19.0L-46.8,-16.0L-48.8,-13.0L-49.8,-10.0L-50.8,-7.0L-52.8,-4.0L-52.8,-1.0L-50.8,2.0L-46.8,5.0L-32.8,8.0L-30.8,11.0L-27.8,14.0L-26.8,17.5L-20.2,17.5L-18.2,14.0L-18.2,11.0L-17.2,8.0L-16.2,5.0L-15.2,2.0L-12.2,-1.0L-12.2,-4.0L-12.2,-7.0L-11.2,-10.0L-10.2,-13.0L-9.2,-16.0L-8.2,-19.0L-6.2,-22.0L-6.2,-26.5Z',
	icon_wavering: 'M-30.8,-26.5L-31.8,-22.0L-33.8,-19.0L-34.8,-16.0L-34.8,-13.0L-34.8,-10.0L-33.8,-7.0L-33.8,-4.0L-33.8,-1.0L-32.8,2.0L-32.8,5.0L-32.8,8.0L-32.8,11.0L-30.8,14.0L-30.8,18.5L-22.2,18.5L-22.2,14.0L-22.2,11.0L-21.2,8.0L-21.2,5.0L-21.2,2.0L-20.2,-1.0L-20.2,-4.0L-20.2,-7.0L-19.2,-10.0L-19.2,-13.0L-18.2,-16.0L-18.2,-19.0L-17.2,-22.0L-17.2,-26.5Z',
	icon_breaking: 'M-40.8,-21.5L-45.8,-17.0L-45.8,-14.0L-45.8,-11.0L-45.8,-8.0L-45.8,-5.0L-44.8,-2.0L-43.8,1.0L-42.8,4.0L-41.8,7.0L-40.8,10.0L-38.8,13.0L-37.8,16.0L-35.8,19.5L-29.2,19.5L-27.2,16.0L-27.2,13.0L-26.2,10.0L-25.2,7.0L-23.2,4.0L-21.2,1.0L-21.2,-2.0L-20.2,-5.0L-20.2,-8.0L-18.2,-11.0L-17.2,-14.0L-16.2,-17.0L-16.2,-21.5Z',
	icon_fleeing: 'M-16.8,-27.5L-43.8,-23.0L-43.8,-20.0L-43.8,-17.0L-44.8,-14.0L-46.8,-11.0L-50.8,-8.0L-51.8,-5.0L-51.8,-2.0L-49.8,1.0L-46.8,4.0L-41.8,7.0L-33.8,10.0L-30.8,13.0L-30.8,17.5L-22.2,17.5L-21.2,13.0L-21.2,10.0L-20.2,7.0L-19.2,4.0L-17.2,1.0L-16.2,-2.0L-15.2,-5.0L-14.2,-8.0L-13.2,-11.0L-12.2,-14.0L-11.2,-17.0L-10.2,-20.0L-9.2,-23.0L-9.2,-27.5Z'
};

QoL_MoraleBars.prototype.refreshCenter = function()
{
	var el = (this.mContainer !== null && this.mContainer.length > 0) ? this.mContainer[0] : null;
	var w = (el !== null && el.clientWidth > 0) ? el.clientWidth : 0;
	var h = (el !== null && el.clientHeight > 0) ? el.clientHeight : 0;
	if (!w || w <= 0)
		w = window.innerWidth || $(window).width() || 1280;
	if (!h || h <= 0)
		h = window.innerHeight || $(window).height() || 720;
	this.mCachedCenterX = w * 0.5;
	this.mCachedCenterY = h * 0.5;
};

QoL_MoraleBars.prototype.create = function( _parentDiv )
{
	var self = this;
	this.mContainer = $('<div class="qol-morale-bars-overlay no-pointer-events"/>').css({
		position: 'absolute',
		top: '0px',
		left: '0px',
		width: '100%',
		height: '100%',
		'pointer-events': 'none'
	});
	// Prepend into TacticalScreen container so tactical HUD panels and tooltips draw above it.
	_parentDiv.prepend(this.mContainer);

	this.mResizeHandler = function()
	{
		self.refreshCenter();
		self.applyAllTransforms();
	};
	$(window).on('resize.qolmb', this.mResizeHandler);
};

QoL_MoraleBars.prototype.destroy = function()
{
	if (this.mResizeHandler !== null)
	{
		$(window).off('resize.qolmb', this.mResizeHandler);
		this.mResizeHandler = null;
	}
	this.clear();
	if (this.mContainer !== null)
	{
		this.mContainer.remove();
		this.mContainer = null;
	}
};

QoL_MoraleBars.prototype.makeSvgEl = function( _tag, _attrs )
{
	var el = document.createElementNS(QoL_MoraleBars.SVG_NS, _tag);
	if (_attrs)
	{
		var keys = Object.keys(_attrs);
		for (var i = 0; i < keys.length; ++i)
		{
			el.setAttribute(keys[i], '' + _attrs[keys[i]]);
		}
	}
	return el;
};

// Precomputes curve geometry in 260x260 local space (centered at 130,130) matching world-space bars.
QoL_MoraleBars.prototype.buildCurveSpec = function( _isLeft, _offsetXWorld, _barLengthWorld, _curvature )
{
	var offWorld = (_offsetXWorld !== undefined && _offsetXWorld !== null) ? _offsetXWorld : 50.0;
	var lenWorld = (_barLengthWorld !== undefined && _barLengthWorld !== null && _barLengthWorld > 10) ? _barLengthWorld : 68.0;
	var curv = (_curvature !== undefined && _curvature !== null) ? Math.max(0.0, _curvature) : 0.15;
	var halfH = (lenWorld * 0.5 / QoL_MoraleBars.ARC_BOX_WORLD) * 100.0;
	var center = QoL_MoraleBars.CENTER;
	var apexDist = (offWorld / QoL_MoraleBars.ARC_BOX_WORLD) * 100.0;
	var apexX = _isLeft ? (center - apexDist) : (center + apexDist);
	var bulge = curv * 12.0;

	if (bulge < 0.25)
	{
		return {
			isLeft: _isLeft,
			straight: true,
			apexX: apexX,
			halfH: halfH,
			cy: center
		};
	}

	var baseR = (halfH * halfH + bulge * bulge) / (2.0 * bulge);
	var halfAngle = Math.asin(Math.min(0.999, halfH / baseR));
	var cx = _isLeft ? (apexX + baseR) : (apexX - baseR);

	return {
		isLeft: _isLeft,
		straight: false,
		apexX: apexX,
		halfH: halfH,
		baseR: baseR,
		halfAngle: halfAngle,
		cx: cx,
		cy: center
	};
};

// Computes (x, y) in 260x260 local space along the curve at _radialShift (>0 outward away from
// character, <0 inward toward character) and _frac (0 = bottom tip, 0.5 = middle, 1 = top tip).
QoL_MoraleBars.prototype.curvePoint = function( _spec, _radialShift, _frac )
{
	if (_spec.straight)
	{
		var dir = _spec.isLeft ? -1.0 : 1.0;
		return {
			x: _spec.apexX + dir * _radialShift,
			y: _spec.cy + _spec.halfH - _frac * (_spec.halfH * 2.0)
		};
	}

	var r = Math.max(6.0, _spec.baseR + _radialShift);
	var half = _spec.halfAngle;
	var span = half * 2.0;
	var angle = _spec.isLeft ? ((Math.PI - half) + _frac * span) : (half - _frac * span);
	return {
		x: _spec.cx + r * Math.cos(angle),
		y: _spec.cy + r * Math.sin(angle)
	};
};

// Computes local tangent rotation angle in degrees so a vertical <rect> aligns along the curve.
QoL_MoraleBars.prototype.curveAngleDeg = function( _spec, _radialShift, _frac )
{
	if (_spec.straight)
		return 0.0;
	var f0 = Math.max(0.0, _frac - 0.005);
	var f1 = Math.min(1.0, _frac + 0.005);
	if (f1 <= f0 + 0.0001)
		return 0.0;
	var p0 = this.curvePoint(_spec, _radialShift, f0);
	var p1 = this.curvePoint(_spec, _radialShift, f1);
	return Math.atan2(p1.x - p0.x, -(p1.y - p0.y)) * (180.0 / Math.PI);
};

// Builds an SVG path string from _fracStart to _fracEnd (bottom-to-top) at _radialShift.
QoL_MoraleBars.prototype.curvePath = function( _spec, _radialShift, _fracStart, _fracEnd )
{
	var f0 = Math.max(0.0, Math.min(1.0, _fracStart));
	var f1 = Math.max(0.0, Math.min(1.0, _fracEnd));
	if (f1 - f0 < 0.005)
		f1 = Math.min(1.0, f0 + 0.005);

	var p0 = this.curvePoint(_spec, _radialShift, f0);
	var p1 = this.curvePoint(_spec, _radialShift, f1);

	if (_spec.straight)
	{
		return 'M ' + p0.x.toFixed(2) + ' ' + p0.y.toFixed(2)
			+ ' L ' + p1.x.toFixed(2) + ' ' + p1.y.toFixed(2);
	}

	var r = Math.max(6.0, _spec.baseR + _radialShift);
	var sweep = _spec.isLeft ? 1 : 0;
	return 'M ' + p0.x.toFixed(2) + ' ' + p0.y.toFixed(2)
		+ ' A ' + r.toFixed(2) + ' ' + r.toFixed(2) + ' 0 0 ' + sweep + ' '
		+ p1.x.toFixed(2) + ' ' + p1.y.toFixed(2);
};

// Splits a total value into (layers * capacity) + barVal, where barVal is in 1..capacity.
QoL_MoraleBars.prototype.splitCapacity = function( _value, _capacity )
{
	var cap = Math.max(10, _capacity || 120);
	var v = Math.max(0, Math.round(_value));
	if (v <= 0)
		return { layers: 0, barVal: 0, cap: cap };
	var layers = Math.floor((v - 1) / cap);
	var barVal = v - layers * cap;
	return { layers: layers, barVal: barVal, cap: cap };
};

QoL_MoraleBars.prototype.createEntry = function( _id )
{
	var canvasPx = QoL_MoraleBars.CANVAS_SIZE + 'px';
	var root = $('<div class="qol-mb-root no-pointer-events"/>').css({
		position: 'absolute',
		top: '0px',
		left: '0px',
		width: canvasPx,
		height: canvasPx,
		display: 'block',
		overflow: 'visible',
		'-webkit-transform-origin': '0 0',
		'transform-origin': '0 0',
		'pointer-events': 'none'
	});

	var turnNum = $('<div class="qol-mb-turn-order no-pointer-events"/>').css({
		left: QoL_MoraleBars.CENTER + 'px',
		bottom: (QoL_MoraleBars.CANVAS_SIZE - (QoL_MoraleBars.CENTER - 36) + 4) + 'px',
		'pointer-events': 'none'
	});

	var svgHost = $('<div class="qol-mb-svg-host no-pointer-events"/>').css({
		position: 'absolute',
		top: '0px',
		left: '0px',
		width: canvasPx,
		height: canvasPx,
		overflow: 'visible',
		'pointer-events': 'none'
	});

	var notchHost = $('<div class="qol-mb-notch-host no-pointer-events"/>').css({
		position: 'absolute',
		top: '0px',
		left: '0px',
		width: canvasPx,
		height: canvasPx,
		display: 'none',
		overflow: 'visible',
		'z-index': 4,
		'pointer-events': 'none'
	});

	var nineLivesWrap = $('<div class="qol-mb-ninelives-wrap no-pointer-events"/>').css({
		position: 'absolute',
		display: 'none',
		overflow: 'visible',
		'pointer-events': 'none'
	});

	var injuryCol = $('<div class="qol-mb-curved-col qol-mb-injury-col no-pointer-events"/>').css({
		position: 'absolute',
		top: '0px',
		left: '0px',
		width: canvasPx,
		height: canvasPx,
		display: 'none',
		overflow: 'visible',
		'pointer-events': 'none'
	});

	var effectCol = $('<div class="qol-mb-curved-col qol-mb-effect-col no-pointer-events"/>').css({
		position: 'absolute',
		top: '0px',
		left: '0px',
		width: canvasPx,
		height: canvasPx,
		display: 'none',
		overflow: 'visible',
		'pointer-events': 'none'
	});

	root.append(turnNum);
	root.append(svgHost);
	root.append(nineLivesWrap);
	root.append(injuryCol);
	root.append(effectCol);
	root.append(notchHost);

	this.mContainer.append(root);

	var entry = {
		id: _id,
		root: root,
		rootEl: root[0],
		turnNum: turnNum,
		turnNumEl: turnNum[0],
		svgHost: svgHost,
		notchHost: notchHost,
		nineLivesWrap: nineLivesWrap,
		injuryCol: injuryCol,
		effectCol: effectCol,
		svgSig: '',
		notchSig: '',
		nineLivesSig: '',
		injurySig: '',
		effectSig: '',
		wx: 0,
		wy: 0,
		tileLevel: 0,
		zIndex: 1000,
		lastZIndex: -1,
		facingRight: true,
		minimalMode: false,
		threatLevel: 0,
		turnOffX: 0.0,
		turnOffY: 0.0,
		drawSvgBars: true,
		chunked: true,
		terrainOcclude: 0.0,
		foliageOcclude: 0.0,
		hp: 0,
		capacity: 120,
		barLength: 68.0,
		offsetX: 50.0,
		offsetY: 28.0,
		curvature: 0.15,
		headArmor: 0,
		bodyArmor: 0,
		hadHeadArmor: false,
		hadBodyArmor: false,
		headDmgAbs: 0,
		bodyDmgAbs: 0,
		hpDmgAbs: 0,
		hpLethal: false,
		nineLivesIcon: '',
		moraleBrush: '',
		moraleOffX: 0.0,
		moraleOffY: 0.0,
		moraleScale: 1.0,
		injuryIcons: [],
		effectIcons: [],
		turnOrder: 0,
		turnNotchFrac: -1,
		opacity: 0.7,
		iconsOpacity: 0.7,
		lastTransform: '',
		lastTurnFontPx: 0
	};
	this.mItems[_id] = entry;
	this.mItemCount += 1;
	return entry;
};

QoL_MoraleBars.prototype.removeEntry = function( _id )
{
	var entry = this.mItems[_id];
	if (entry === undefined)
		return;

	entry.root.remove();
	delete this.mItems[_id];
	this.mItemCount = Math.max(0, this.mItemCount - 1);
};

// Build a transformed canvas-space polygon + tight AABB for the actor's native morale flag,
// or null when the actor has no visible morale flag (or is elevated above camera level).
// Pure JS geometric clipping avoids SVG <mask> / <clipPath> url(#...) references, which fail
// inside GPU-composited translate3d() layers in Coherent UI and can hide the entire bar.
QoL_MoraleBars.MORALE_MASK_POLYS = null;

QoL_MoraleBars.getMoraleBasePoly = function( _brush )
{
	if (QoL_MoraleBars.MORALE_MASK_POLYS === null)
	{
		QoL_MoraleBars.MORALE_MASK_POLYS = {};
		var keys = Object.keys(QoL_MoraleBars.MORALE_MASK_PATHS);
		for (var i = 0; i < keys.length; ++i)
		{
			var k = keys[i];
			var d = QoL_MoraleBars.MORALE_MASK_PATHS[k];
			var pts = [];
			var re = /(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)/g;
			var m;
			while ((m = re.exec(d)) !== null)
			{
				pts.push([parseFloat(m[1]), parseFloat(m[2])]);
			}
			QoL_MoraleBars.MORALE_MASK_POLYS[k] = pts;
		}
	}
	return QoL_MoraleBars.MORALE_MASK_POLYS[_brush] || QoL_MoraleBars.MORALE_MASK_POLYS.icon_confident;
};

QoL_MoraleBars.prototype.buildMoraleFlagPoly = function( _entry )
{
	if (!_entry.moraleBrush || _entry.tileLevel > this.mCam.level)
		return null;

	var basePts = QoL_MoraleBars.getMoraleBasePoly(_entry.moraleBrush);
	if (!basePts || basePts.length < 3)
		return null;

	var u = 100.0 / QoL_MoraleBars.ARC_BOX_WORLD;
	var mScale = (_entry.moraleScale > 0) ? _entry.moraleScale : 1.0;
	var ax = QoL_MoraleBars.CENTER + _entry.moraleOffX * u;
	var ay = QoL_MoraleBars.CENTER + (_entry.offsetY - _entry.moraleOffY) * u;
	var sx = (_entry.facingRight ? 1.0 : -1.0) * u * mScale;
	var sy = u * mScale;

	var pts = [];
	var minX = 1e9, maxX = -1e9, minY = 1e9, maxY = -1e9;
	for (var i = 0; i < basePts.length; ++i)
	{
		var x = ax + basePts[i][0] * sx;
		var y = ay + basePts[i][1] * sy;
		pts.push([x, y]);
		if (x < minX) minX = x;
		if (x > maxX) maxX = x;
		if (y < minY) minY = y;
		if (y > maxY) maxY = y;
	}
	return { pts: pts, minX: minX, maxX: maxX, minY: minY, maxY: maxY };
};

QoL_MoraleBars.prototype.isPointInMoralePoly = function( _poly, _x, _y )
{
	if (_poly === null || _poly === undefined)
		return false;
	if (_x < _poly.minX || _x > _poly.maxX || _y < _poly.minY || _y > _poly.maxY)
		return false;

	var pts = _poly.pts;
	var inside = false;
	for (var i = 0, j = pts.length - 1; i < pts.length; j = i++)
	{
		var xi = pts[i][0], yi = pts[i][1];
		var xj = pts[j][0], yj = pts[j][1];
		var intersect = ((yi > _y) !== (yj > _y))
			&& (_x < (xj - xi) * (_y - yi) / (yj - yi) + xi);
		if (intersect)
			inside = !inside;
	}
	return inside;
};

QoL_MoraleBars.prototype.isArcPointOccluded = function( _poly, _clipBottomY, _x, _y )
{
	if (_clipBottomY !== undefined && _clipBottomY < 9000 && _y > _clipBottomY)
		return true;
	return this.isPointInMoralePoly(_poly, _x, _y);
};

// Splits [fA, fB] into visible sub-ranges outside the morale flag polygon and terrain clip line.
QoL_MoraleBars.prototype.visibleArcRanges = function( _spec, _rShift, _fA, _fB, _poly, _clipBottomY )
{
	if (_fB <= _fA + 0.001)
		return [];
	if (_poly === null && (_clipBottomY === undefined || _clipBottomY >= 9000))
		return [[_fA, _fB]];

	var steps = 28;
	var ranges = [];
	var segStart = null;
	for (var i = 0; i <= steps; ++i)
	{
		var f = _fA + (_fB - _fA) * (i / steps);
		var pt = this.curvePoint(_spec, _rShift, f);
		var occ = this.isArcPointOccluded(_poly, _clipBottomY, pt.x, pt.y);
		if (!occ)
		{
			if (segStart === null)
				segStart = f;
		}
		else if (segStart !== null)
		{
			var prevF = _fA + (_fB - _fA) * ((i - 1) / steps);
			if (prevF > segStart + 0.004)
				ranges.push([segStart, prevF]);
			segStart = null;
		}
	}
	if (segStart !== null && _fB > segStart + 0.004)
		ranges.push([segStart, _fB]);
	return ranges;
};

// Renders one curved SVG bar section out of small discrete chunks along the curve.
QoL_MoraleBars.prototype.renderChunkedArcSection = function( _svg, _spec, _opts )
{
	var value = Math.max(0, Math.round(_opts.value));
	var hadBefore = (_opts.hadBefore === true);
	var rShift = _opts.radialShift;
	var fStart = _opts.fracStart;
	var fEnd = _opts.fracEnd;
	var fSpan = fEnd - fStart;
	var strokeW = QoL_MoraleBars.STROKE_W;
	var moralePoly = _opts.moralePoly || null;
	var clipBottomY = _opts.clipBottomY;

	if (value <= 0 && !hadBefore)
		return;

	var arcLen = (_spec.halfH * 2.0) * fSpan;
	var segCount = Math.max(3, Math.min(24, Math.round(arcLen / 5.2)));
	var segStep = arcLen / segCount;
	var chunkH = Math.max(2.4, segStep - 1.05);
	var chunkW = strokeW;

	var split = this.splitCapacity(value, _opts.capacity);
	var hasFill = (value > 0);
	var hasBackingLayer = (split.layers > 0);
	var fillFrac = hasFill ? Math.max(0.035, split.barVal / split.cap) : 0.0;
	var filledSegs = hasFill ? Math.max(1, Math.min(segCount, Math.round(fillFrac * segCount))) : 0;

	var hasDmg = hasFill && (_opts.isLethal === true || _opts.dmgAbs > 0.05);
	var dmgTopMin = segCount + 1;
	var dmgTopMax = -1;
	var dmgSpillMin = segCount + 1;
	var dmgSpillMax = -1;

	if (hasDmg)
	{
		var afterVal = (_opts.isLethal === true) ? 0 : Math.max(0, Math.round(value - _opts.dmgAbs));
		var afterSplit = this.splitCapacity(afterVal, split.cap);
		var breaksLayer = (afterVal <= 0 || afterSplit.layers < split.layers);

		if (afterVal <= 0 && hasBackingLayer)
		{
			dmgTopMin = 0;
			dmgTopMax = segCount - 1;
		}
		else if (breaksLayer)
		{
			dmgTopMin = 0;
			dmgTopMax = filledSegs - 1;
			if (hasBackingLayer && filledSegs < segCount)
			{
				var spillStart = (split.layers - afterSplit.layers >= 2)
					? filledSegs
					: Math.max(filledSegs, Math.floor((afterSplit.barVal / split.cap) * segCount));
				if (spillStart < segCount)
				{
					dmgSpillMin = spillStart;
					dmgSpillMax = segCount - 1;
				}
			}
		}
		else
		{
			var afterSegs = Math.floor((afterSplit.barVal / split.cap) * segCount);
			if (afterSegs < filledSegs)
			{
				dmgTopMin = afterSegs;
				dmgTopMax = filledSegs - 1;
			}
		}
	}

	for (var i = 0; i < segCount; ++i)
	{
		var fMid = fStart + fSpan * ((i + 0.5) / segCount);
		var pt = this.curvePoint(_spec, rShift, fMid);
		if (this.isArcPointOccluded(moralePoly, clipBottomY, pt.x, pt.y))
			continue;
		var deg = this.curveAngleDeg(_spec, rShift, fMid);

		var isFilled = (i < filledSegs);
		var isTopDmg = (i >= dmgTopMin && i <= dmgTopMax);
		var isSpillDmg = (i >= dmgSpillMin && i <= dmgSpillMax);

		var fillCol;
		var fillOp = '1';
		var blink = false;

		if (isTopDmg)
		{
			fillCol = _opts.dmgColor;
			blink = (_opts.blinkDmg === true);
		}
		else if (isSpillDmg)
		{
			fillCol = _opts.dmgColor;
			fillOp = '0.75';
			blink = (_opts.blinkDmg === true);
		}
		else if (isFilled)
		{
			fillCol = hasBackingLayer ? _opts.topFillColor : _opts.fillColor;
		}
		else if (hasBackingLayer)
		{
			fillCol = _opts.backingColor;
		}
		else
		{
			fillCol = 'rgba(18, 14, 12, 0.48)';
		}

		var attrs = {
			x: (-chunkW * 0.5).toFixed(2),
			y: (-chunkH * 0.5).toFixed(2),
			width: chunkW.toFixed(2),
			height: chunkH.toFixed(2),
			rx: '0.75',
			ry: '0.75',
			fill: fillCol,
			'fill-opacity': fillOp,
			stroke: '#000000',
			'stroke-opacity': (isFilled || hasBackingLayer) ? '0.94' : '0.84',
			'stroke-width': '1.25',
			transform: 'translate(' + pt.x.toFixed(2) + ',' + pt.y.toFixed(2) + ')' + (Math.abs(deg) > 0.05 ? (' rotate(' + deg.toFixed(2) + ')') : '')
		};

		var rect = this.makeSvgEl('rect', attrs);
		if (blink)
			rect.setAttribute('class', 'qol-mb-dmg-blinking');
		_svg.appendChild(rect);
	}
};

// Appends one curved SVG bar section (chunked or smooth depending on _opts.chunked).
QoL_MoraleBars.prototype.renderArcSection = function( _svg, _spec, _opts )
{
	if (_opts.chunked === true)
	{
		this.renderChunkedArcSection(_svg, _spec, _opts);
		return;
	}

	var value = Math.max(0, Math.round(_opts.value));
	var hadBefore = (_opts.hadBefore === true);
	var rShift = _opts.radialShift;
	var fStart = _opts.fracStart;
	var fEnd = _opts.fracEnd;
	var fSpan = fEnd - fStart;
	var strokeW = QoL_MoraleBars.STROKE_W;
	var moralePoly = _opts.moralePoly || null;
	var clipBottomY = _opts.clipBottomY;

	if (value <= 0 && !hadBefore)
		return;

	var split = this.splitCapacity(value, _opts.capacity);
	var hasFill = (value > 0);
	var hasBackingLayer = (split.layers > 0);
	var fillFrac = hasFill ? Math.max(0.035, split.barVal / split.cap) : 0.0;
	var fillEnd = fStart + fSpan * fillFrac;

	var self = this;
	var appendSubPaths = function( _fA, _fB, _makeAttrs, _blink )
	{
		var ranges = self.visibleArcRanges(_spec, rShift, _fA, _fB, moralePoly, clipBottomY);
		for (var r = 0; r < ranges.length; ++r)
		{
			var d = self.curvePath(_spec, rShift, ranges[r][0], ranges[r][1]);
			var el = self.makeSvgEl('path', _makeAttrs(d));
			if (_blink)
				el.setAttribute('class', 'qol-mb-dmg-blinking');
			_svg.appendChild(el);
		}
	};

	// 1. Full 120-unit track with crisp thin black border (layered backing when > capacity)
	appendSubPaths(fStart, fEnd, function( d ) {
		return {
			d: d,
			fill: 'none',
			stroke: '#000000',
			'stroke-opacity': hasBackingLayer ? '0.94' : '0.88',
			'stroke-width': (strokeW + 2.2).toFixed(2),
			'stroke-linecap': 'round'
		};
	}, false);
	appendSubPaths(fStart, fEnd, function( d ) {
		return {
			d: d,
			fill: 'none',
			stroke: hasBackingLayer ? _opts.backingColor : 'rgba(18, 14, 12, 0.48)',
			'stroke-width': strokeW.toFixed(2),
			'stroke-linecap': 'round'
		};
	}, false);

	if (!hasFill)
		return;

	// 2. Active draining curved bar with thin black border
	appendSubPaths(fStart, fillEnd, function( d ) {
		return {
			d: d,
			fill: 'none',
			stroke: '#000000',
			'stroke-opacity': '0.95',
			'stroke-width': (strokeW + 2.0).toFixed(2),
			'stroke-linecap': 'round'
		};
	}, false);
	appendSubPaths(fStart, fillEnd, function( d ) {
		return {
			d: d,
			fill: 'none',
			stroke: hasBackingLayer ? _opts.topFillColor : _opts.fillColor,
			'stroke-width': strokeW.toFixed(2),
			'stroke-linecap': 'round'
		};
	}, false);

	// 3. Damage preview along the active bar (and spillover into backing layer if it breaks through)
	var hasDmg = (_opts.isLethal === true || _opts.dmgAbs > 0.05);
	if (hasDmg)
	{
		var afterVal = (_opts.isLethal === true) ? 0 : Math.max(0, value - _opts.dmgAbs);
		var afterSplit = this.splitCapacity(afterVal, split.cap);
		var previewStart;
		var breaksLayer = (afterVal <= 0 || afterSplit.layers < split.layers);

		if (breaksLayer)
			previewStart = fStart;
		else
			previewStart = fStart + fSpan * (afterSplit.barVal / split.cap);

		if (afterVal <= 0 && hasBackingLayer)
		{
			appendSubPaths(fStart, fEnd, function( d ) {
				return {
					d: d,
					fill: 'none',
					stroke: _opts.dmgColor,
					'stroke-width': (strokeW + 0.2).toFixed(2),
					'stroke-linecap': 'round'
				};
			}, _opts.blinkDmg);
		}
		else
		{
			if (fillEnd > previewStart + 0.002)
			{
				appendSubPaths(previewStart, fillEnd, function( d ) {
					return {
						d: d,
						fill: 'none',
						stroke: _opts.dmgColor,
						'stroke-width': (strokeW + 0.2).toFixed(2),
						'stroke-linecap': 'round'
					};
				}, _opts.blinkDmg);
			}

			if (breaksLayer && hasBackingLayer && fillEnd < fEnd - 0.005)
			{
				var spillStart = (split.layers - afterSplit.layers >= 2)
					? fillEnd
					: Math.max(fillEnd, fStart + fSpan * (afterSplit.barVal / split.cap));
				if (fEnd > spillStart + 0.002)
				{
					appendSubPaths(spillStart, fEnd, function( d ) {
						return {
							d: d,
							fill: 'none',
							stroke: _opts.dmgColor,
							'stroke-opacity': '0.72',
							'stroke-width': (strokeW + 0.1).toFixed(2),
							'stroke-linecap': 'round'
						};
					}, _opts.blinkDmg);
				}
			}
		}
	}
};

QoL_MoraleBars.prototype.renderTurnNotch = function( _entry, _spec, _clipBottomY, _moralePoly )
{
	var frac = _entry.turnNotchFrac;
	if (frac === undefined || frac === null || frac < 0.0)
	{
		if (_entry.notchSig !== 'none')
		{
			_entry.notchSig = 'none';
			_entry.notchHost.empty();
			_entry.notchHost.css('display', 'none');
		}
		return;
	}

	var f = Math.max(0.04, Math.min(0.96, frac));
	var isWaited = (_entry.waited === true);
	// Place a crisp yellow dot (or two paired dots when waited) tucked along the inner side of the Health bar
	var pt = this.curvePoint(_spec, -6.0, f);
	if (this.isArcPointOccluded(_moralePoly, _clipBottomY, pt.x, pt.y))
	{
		if (_entry.notchSig !== 'clipped')
		{
			_entry.notchSig = 'clipped';
			_entry.notchHost.empty();
			_entry.notchHost.css('display', 'none');
		}
		return;
	}
	var op = Math.max(0.25, _entry.opacity);
	var sig = pt.x.toFixed(1) + ',' + pt.y.toFixed(1) + '|' + (isWaited ? 'W' : 'N') + '|' + _spec.halfH.toFixed(1) + '|' + Math.round(op * 100);

	if (_entry.notchSig !== sig)
	{
		_entry.notchSig = sig;
		_entry.notchHost.empty();

		var cs = QoL_MoraleBars.CANVAS_SIZE;
		var svg = this.makeSvgEl('svg', {
			viewBox: '0 0 ' + cs + ' ' + cs,
			width: cs,
			height: cs
		});
		svg.style.display = 'block';
		svg.style.overflow = 'visible';
		svg.style.pointerEvents = 'none';
		svg.style.opacity = '' + op;

		if (isWaited)
		{
			var dF = 3.2 / Math.max(20.0, _spec.halfH * 2.0);
			var pt1 = this.curvePoint(_spec, -6.0, Math.min(0.98, f + dF));
			var pt2 = this.curvePoint(_spec, -6.0, Math.max(0.02, f - dF));
			svg.appendChild(this.makeSvgEl('circle', {
				cx: pt1.x.toFixed(2),
				cy: pt1.y.toFixed(2),
				r: '2.25',
				fill: '#ffd836',
				stroke: '#000000',
				'stroke-width': '1.3'
			}));
			svg.appendChild(this.makeSvgEl('circle', {
				cx: pt2.x.toFixed(2),
				cy: pt2.y.toFixed(2),
				r: '2.25',
				fill: '#ffd836',
				stroke: '#000000',
				'stroke-width': '1.3'
			}));
		}
		else
		{
			svg.appendChild(this.makeSvgEl('circle', {
				cx: pt.x.toFixed(2),
				cy: pt.y.toFixed(2),
				r: '2.6',
				fill: '#ffd836',
				stroke: '#000000',
				'stroke-width': '1.4'
			}));
		}

		_entry.notchHost[0].appendChild(svg);
		_entry.notchHost.css('display', 'block');
	}
};

QoL_MoraleBars.prototype.renderNineLives = function( _entry, _spec, _clipBottomY )
{
	var icon = _entry.nineLivesIcon || '';
	var basePt = this.curvePoint(_spec, 0.0, 0.0);
	if (icon === '' || (_clipBottomY !== undefined && basePt.y > _clipBottomY))
	{
		if (_entry.nineLivesSig !== 'none')
		{
			_entry.nineLivesSig = 'none';
			_entry.nineLivesWrap.empty();
			_entry.nineLivesWrap.css('display', 'none');
		}
		return false;
	}

	var iconSz = 18;
	var iconOp = _entry.iconsOpacity;
	var sig = icon + '|' + basePt.x.toFixed(1) + '|' + basePt.y.toFixed(1) + '|' + Math.round(iconOp * 100);

	if (_entry.nineLivesSig !== sig)
	{
		_entry.nineLivesSig = sig;
		_entry.nineLivesWrap.empty();
		_entry.nineLivesWrap.append(
			$('<img class="qol-mb-ninelives-icon no-pointer-events"/>')
				.attr('src', Path.GFX + icon)
				.css({
					width: iconSz + 'px',
					height: iconSz + 'px',
					display: 'block',
					'pointer-events': 'none'
				})
		);
		_entry.nineLivesWrap.css({
			display: 'block',
			left: Math.round(basePt.x - iconSz * 0.5) + 'px',
			top: Math.round(basePt.y - iconSz * 0.32) + 'px',
			width: iconSz + 'px',
			height: iconSz + 'px',
			opacity: iconOp
		});
	}
	return true;
};

// Places a column of icons along the exact bar curvature at _radialShift (negative = inside
// Health bar toward character; positive = outside Armor bar away from character).
// When _topDown is true, icons start near the top of the arc and stack downward.
QoL_MoraleBars.prototype.renderCurvedIconColumn = function( _container, _sigProp, _entry, _spec, _icons, _radialShift, _minFrac, _clipBottomY, _topDown )
{
	var icons = jQuery.isArray(_icons) ? _icons : [];
	if (icons.length === 0)
	{
		if (_entry[_sigProp] !== 'empty')
		{
			_entry[_sigProp] = 'empty';
			_container.empty();
			_container.css('display', 'none');
		}
		return;
	}

	var count = icons.length;
	var topDown = (_topDown === true);
	var arcHeight = _spec.halfH * 2.0;
	var sz = (count <= 4) ? 17 : ((count <= 6) ? 15 : 13);
	var minFrac = _minFrac;
	var maxFrac = topDown ? 0.92 : 0.96;
	var idealStep = (sz + 1.5) / arcHeight;
	var stepFrac = (count <= 1) ? 0.0 : Math.min(idealStep, (maxFrac - minFrac) / (count - 1));

	var iconOp = _entry.iconsOpacity;
	var clipKey = (_clipBottomY !== undefined && _clipBottomY < 9000) ? Math.round(_clipBottomY) : 9999;
	var sig = [
		icons.join(','),
		topDown ? 'TD' : 'BU',
		_spec.isLeft ? 'L' : 'R',
		_spec.apexX.toFixed(1),
		_spec.halfH.toFixed(1),
		_spec.straight ? 'S' : _spec.baseR.toFixed(1),
		_radialShift.toFixed(1),
		minFrac.toFixed(2),
		Math.round(iconOp * 100),
		clipKey
	].join('|');

	if (_entry[_sigProp] !== sig)
	{
		_entry[_sigProp] = sig;
		_container.empty();

		var shown = 0;
		for (var k = 0; k < count; ++k)
		{
			var frac = topDown
				? Math.max(minFrac, maxFrac - k * stepFrac)
				: Math.min(maxFrac, minFrac + k * stepFrac);
			var pt = this.curvePoint(_spec, _radialShift, frac);
			if (_clipBottomY !== undefined && pt.y > _clipBottomY)
				continue;
			++shown;
			var wrap = $('<div class="qol-mb-side-icon-wrap no-pointer-events"/>').css({
				position: 'absolute',
				display: 'block',
				left: Math.round(pt.x - sz * 0.5) + 'px',
				top: Math.round(pt.y - sz * 0.5) + 'px',
				width: sz + 'px',
				height: sz + 'px',
				opacity: iconOp,
				'pointer-events': 'none'
			});
			wrap.append($('<img class="qol-mb-side-icon no-pointer-events"/>').attr('src', Path.GFX + icons[k]).css({
				width: sz + 'px',
				height: sz + 'px',
				display: 'block',
				'pointer-events': 'none'
			}));
			_container.append(wrap);
		}

		_container.css('display', shown > 0 ? 'block' : 'none');
	}
};

// Helper: draws a crisp red (1-shot) or yellow (2-shot) exclamation mark into _svg at (_exX, _exY).
QoL_MoraleBars.prototype.appendThreatExclamation = function( _svg, _exX, _exY, _threat, _ringed )
{
	var isOneShot = (_threat >= 2);
	var fillCol = isOneShot ? '#ff2c24' : '#ffd526';
	var glowCol = isOneShot ? 'rgba(255, 44, 36, 0.45)' : 'rgba(255, 213, 38, 0.35)';
	var stemW = isOneShot ? 6.6 : 5.8;
	var stemH = isOneShot ? 21.0 : 19.0;
	var dotR = isOneShot ? 3.9 : 3.5;

	_svg.appendChild(this.makeSvgEl('circle', {
		cx: _exX.toFixed(2),
		cy: _exY.toFixed(2),
		r: isOneShot ? '16.5' : '15.0',
		fill: glowCol
	}));

	if (_ringed)
	{
		_svg.appendChild(this.makeSvgEl('circle', {
			cx: _exX.toFixed(2),
			cy: _exY.toFixed(2),
			r: isOneShot ? '18.5' : '17.0',
			fill: 'none',
			stroke: fillCol,
			'stroke-width': '2.0',
			'stroke-dasharray': '4.5,3.5'
		}));
	}

	var topW = stemW * 0.56;
	var botW = stemW * 0.36;
	var stemTop = _exY - stemH * 0.68;
	var stemBot = _exY + stemH * 0.32;
	var stemPts = [
		(_exX - topW).toFixed(2) + ',' + stemTop.toFixed(2),
		(_exX + topW).toFixed(2) + ',' + stemTop.toFixed(2),
		(_exX + botW).toFixed(2) + ',' + stemBot.toFixed(2),
		(_exX - botW).toFixed(2) + ',' + stemBot.toFixed(2)
	].join(' ');
	_svg.appendChild(this.makeSvgEl('polygon', {
		points: stemPts,
		fill: fillCol,
		stroke: '#000000',
		'stroke-width': '2.2',
		'stroke-linejoin': 'round'
	}));

	_svg.appendChild(this.makeSvgEl('circle', {
		cx: _exX.toFixed(2),
		cy: (stemBot + dotR + 3.4).toFixed(2),
		r: dotR.toFixed(2),
		fill: fillCol,
		stroke: '#000000',
		'stroke-width': '2.2'
	}));
};

// Helper: draws a subtle ground reticle under a threatening enemy causing a hovered/move-preview '!'
QoL_MoraleBars.prototype.appendThreatReticle = function( _svg, _threatHighlight )
{
	var isOneShot = (_threatHighlight >= 2);
	var col = isOneShot ? '#ff332b' : '#ffd526';
	var fillCol = isOneShot ? 'rgba(255, 44, 36, 0.16)' : 'rgba(255, 213, 38, 0.14)';
	var cx = QoL_MoraleBars.CENTER;
	var cy = QoL_MoraleBars.CENTER + 30.0;
	var rx = 34.0;
	var ry = 16.5;

	_svg.appendChild(this.makeSvgEl('ellipse', {
		cx: cx.toFixed(1),
		cy: cy.toFixed(1),
		rx: rx.toFixed(1),
		ry: ry.toFixed(1),
		fill: fillCol,
		stroke: '#000000',
		'stroke-width': '5.2',
		'stroke-dasharray': '11,6'
	}));
	_svg.appendChild(this.makeSvgEl('ellipse', {
		cx: cx.toFixed(1),
		cy: cy.toFixed(1),
		rx: rx.toFixed(1),
		ry: ry.toFixed(1),
		fill: 'none',
		stroke: col,
		'stroke-width': '2.8',
		'stroke-dasharray': '11,6'
	}));

	var ticks = [
		[cx - rx - 5, cy, cx - rx + 4, cy],
		[cx + rx - 4, cy, cx + rx + 5, cy],
		[cx, cy - ry - 4, cx, cy - ry + 3],
		[cx, cy + ry - 3, cx, cy + ry + 4]
	];
	for (var i = 0; i < ticks.length; ++i)
	{
		var tk = ticks[i];
		_svg.appendChild(this.makeSvgEl('line', {
			x1: tk[0].toFixed(1), y1: tk[1].toFixed(1),
			x2: tk[2].toFixed(1), y2: tk[3].toFixed(1),
			stroke: '#000000', 'stroke-width': '4.2', 'stroke-linecap': 'round'
		}));
		_svg.appendChild(this.makeSvgEl('line', {
			x1: tk[0].toFixed(1), y1: tk[1].toFixed(1),
			x2: tk[2].toFixed(1), y2: tk[3].toFixed(1),
			stroke: col, 'stroke-width': '2.2', 'stroke-linecap': 'round'
		}));
	}
};

// Rebuilds SVG/icons in 260x260 local space ONLY when actor stats/facing/curve settings change.
// NEVER called on camera drag or zoom!
QoL_MoraleBars.prototype.renderEntryContent = function( _entry )
{
	var fullyOccluded = (_entry.terrainOcclude >= 0.99 || _entry.foliageOcclude >= 0.95);
	if (fullyOccluded)
	{
		_entry.root.css('display', 'none');
		return;
	}
	_entry.root.css('display', 'block');

	var isLeft = _entry.facingRight;
	var spec = this.buildCurveSpec(isLeft, _entry.offsetX, _entry.barLength, _entry.curvature);

	// Position turn order number above the character with configurable horizontal/vertical offsets
	var topY = QoL_MoraleBars.CENTER - spec.halfH;
	_entry.turnNum.css({
		left: Math.round(QoL_MoraleBars.CENTER + _entry.turnOffX) + 'px',
		bottom: Math.round(QoL_MoraleBars.CANVAS_SIZE - topY + 4 + _entry.turnOffY) + 'px'
	});

	// Minimal battlefield UI mode (or move-preview destination tile threat '!'): show NO bars, dots,
	// Nine Lives, or icon columns — only threat '!' badges and threatening-enemy ground reticles.
	if (_entry.minimalMode === true || _entry.isMovePreview === true)
	{
		var isMovePrev = (_entry.isMovePreview === true);
		var collat = _entry.collateralThreat || 0;
		var threat = Math.max(_entry.threatLevel || 0, collat);
		var ringed = isMovePrev || (collat > 0);
		var thHigh = _entry.threatHighlight || 0;
		var minSig = (isMovePrev ? 'MP|' : 'MIN|') + threat + '|' + (ringed ? 'R' : 'N') + '|TH' + thHigh + '|' + (isLeft ? 'L' : 'R') + '|' + Math.round(_entry.offsetX * 10) + '|' + Math.round(_entry.opacity * 100);
		if (_entry.svgSig !== minSig)
		{
			_entry.svgSig = minSig;
			_entry.svgHost.empty();
			if (threat >= 1 || thHigh >= 1)
			{
				var csM = QoL_MoraleBars.CANVAS_SIZE;
				var svgM = this.makeSvgEl('svg', {
					viewBox: '0 0 ' + csM + ' ' + csM,
					width: csM,
					height: csM
				});
				svgM.style.display = 'block';
				svgM.style.overflow = 'visible';
				svgM.style.pointerEvents = 'none';
				svgM.style.opacity = '' + Math.max(0.88, _entry.opacity);

				if (thHigh >= 1)
					this.appendThreatReticle(svgM, thHigh);

				if (threat >= 1)
				{
					var exX = isMovePrev ? QoL_MoraleBars.CENTER : spec.apexX;
					var exY = isMovePrev ? (QoL_MoraleBars.CENTER - 4.0) : (QoL_MoraleBars.CENTER - 2.0);
					this.appendThreatExclamation(svgM, exX, exY, threat, ringed);
				}

				_entry.svgHost[0].appendChild(svgM);
			}
		}

		if (_entry.notchSig !== 'none')
		{
			_entry.notchSig = 'none';
			_entry.notchHost.empty();
			_entry.notchHost.css('display', 'none');
		}
		if (_entry.nineLivesSig !== 'none')
		{
			_entry.nineLivesSig = 'none';
			_entry.nineLivesWrap.empty();
			_entry.nineLivesWrap.css('display', 'none');
		}
		if (_entry.injurySig !== 'empty')
		{
			_entry.injurySig = 'empty';
			_entry.injuryCol.empty();
			_entry.injuryCol.css('display', 'none');
		}
		if (_entry.effectSig !== 'empty')
		{
			_entry.effectSig = 'empty';
			_entry.effectCol.empty();
			_entry.effectCol.css('display', 'none');
		}
		return;
	}

	// Terrain height-level ridge clipping (cuts off bottom fraction sitting behind a taller southern hill)
	var clipBottomY = (_entry.terrainOcclude > 0.01)
		? (topY + (1.0 - _entry.terrainOcclude) * (spec.halfH * 2.0))
		: 9999;

	var moralePoly = this.buildMoraleFlagPoly(_entry);
	var hasMoraleMask = (moralePoly !== null);
	var fullCollat = _entry.collateralThreat || 0;
	var fullThHigh = _entry.threatHighlight || 0;
	var svgSig = (_entry.drawSvgBars || fullCollat > 0 || fullThHigh > 0) ? [
		_entry.drawSvgBars ? 'SVG' : 'OVL',
		'CT' + fullCollat,
		'TH' + fullThHigh,
		_entry.chunked ? 'C' : 'S',
		isLeft ? 'L' : 'R',
		_entry.capacity,
		Math.round(_entry.barLength * 10),
		Math.round(_entry.offsetX * 10),
		Math.round(_entry.offsetY * 10),
		Math.round(_entry.curvature * 100),
		_entry.hp,
		_entry.headArmor,
		_entry.hadHeadArmor ? 'H' : '',
		_entry.bodyArmor,
		_entry.hadBodyArmor ? 'B' : '',
		Math.round(_entry.headDmgAbs * 10),
		Math.round(_entry.bodyDmgAbs * 10),
		Math.round(_entry.hpDmgAbs * 10),
		_entry.hpLethal ? 'K' : '',
		Math.round(_entry.opacity * 100),
		Math.round(_entry.terrainOcclude * 100),
		hasMoraleMask ? (_entry.moraleBrush + ',' + Math.round(_entry.moraleOffX) + ',' + Math.round(_entry.moraleOffY) + ',' + Math.round(_entry.moraleScale * 100)) : ''
	].join('|') : 'WORLD';

	if (_entry.svgSig !== svgSig)
	{
		_entry.svgSig = svgSig;
		_entry.svgHost.empty();

		if (_entry.drawSvgBars || fullCollat > 0 || fullThHigh > 0)
		{
			var cs = QoL_MoraleBars.CANVAS_SIZE;
			var svg = this.makeSvgEl('svg', {
				viewBox: '0 0 ' + cs + ' ' + cs,
				width: cs,
				height: cs
			});
			svg.style.display = 'block';
			svg.style.overflow = 'visible';
			svg.style.pointerEvents = 'none';
			svg.style.opacity = '' + (_entry.drawSvgBars ? _entry.opacity : Math.max(0.88, _entry.opacity));

			if (fullThHigh >= 1)
				this.appendThreatReticle(svg, fullThHigh);

			if (_entry.drawSvgBars)
			{
				// Outer arc (outside Health): Head Armor top half + gap + Body Armor bottom half
				this.renderArcSection(svg, spec, {
					chunked: _entry.chunked,
					value: _entry.headArmor,
					hadBefore: _entry.hadHeadArmor,
					capacity: _entry.capacity,
					radialShift: QoL_MoraleBars.ARMOR_SHIFT,
					fracStart: 0.56,
					fracEnd: 1.0,
					fillColor: '#dce3ec',
					topFillColor: '#f2f6fc',
					backingColor: '#6c7684',
					dmgColor: '#ffffff',
					blinkDmg: true,
					dmgAbs: _entry.headDmgAbs,
					isLethal: false,
					moralePoly: moralePoly,
					clipBottomY: clipBottomY
				});

				this.renderArcSection(svg, spec, {
					chunked: _entry.chunked,
					value: _entry.bodyArmor,
					hadBefore: _entry.hadBodyArmor,
					capacity: _entry.capacity,
					radialShift: QoL_MoraleBars.ARMOR_SHIFT,
					fracStart: 0.0,
					fracEnd: 0.44,
					fillColor: '#9aa5b3',
					topFillColor: '#bcc7d6',
					backingColor: '#48515d',
					dmgColor: '#ffffff',
					blinkDmg: true,
					dmgAbs: _entry.bodyDmgAbs,
					isLethal: false,
					moralePoly: moralePoly,
					clipBottomY: clipBottomY
				});

				// Inner arc: Health (full curve; deeper crimson backing when > capacity)
				this.renderArcSection(svg, spec, {
					chunked: _entry.chunked,
					value: _entry.hp,
					hadBefore: true,
					capacity: _entry.capacity,
					radialShift: 0.0,
					fracStart: 0.0,
					fracEnd: 1.0,
					fillColor: '#e62d26',
					topFillColor: '#ff5238',
					backingColor: '#7f1411',
					dmgColor: '#ffd82b',
					blinkDmg: false,
					dmgAbs: _entry.hpDmgAbs,
					isLethal: _entry.hpLethal,
					moralePoly: moralePoly,
					clipBottomY: clipBottomY
				});
			}

			if (fullCollat >= 1)
			{
				this.appendThreatExclamation(svg, QoL_MoraleBars.CENTER, QoL_MoraleBars.CENTER - 42.0, fullCollat, true);
			}

			_entry.svgHost[0].appendChild(svg);
		}
	}

	this.renderTurnNotch(_entry, spec, clipBottomY, moralePoly);
	var hasNineLives = this.renderNineLives(_entry, spec, clipBottomY);

	// 1. Injuries & bleeding column curved along the INSIDE of the Health bar (top-down, staying above Nine Lives)
	var injMinFrac = hasNineLives ? 0.24 : 0.08;
	this.renderCurvedIconColumn(_entry.injuryCol, 'injurySig', _entry, spec, _entry.injuryIcons, -14.0, injMinFrac, clipBottomY, true);

	// 2. Active status effects column curved along the OUTSIDE of the Armor bar
	var hasAnyArmorBar = (_entry.headArmor > 0 || _entry.hadHeadArmor || _entry.bodyArmor > 0 || _entry.hadBodyArmor);
	var effectShift = hasAnyArmorBar ? (QoL_MoraleBars.ARMOR_SHIFT + 13.5) : 13.5;
	this.renderCurvedIconColumn(_entry.effectCol, 'effectSig', _entry, spec, _entry.effectIcons, effectShift, 0.08, clipBottomY, false);
};

// Pure GPU transform update: zero DOM rebuilds, zero layout reflows, sub-pixel accurate.
QoL_MoraleBars.prototype.applyTransform = function( _entry )
{
	var cam = this.mCam;
	var f = 1.0 / (cam.zoom * cam.uiScale);
	var sx, sy, boxSize, turnFontPx;

	if (_entry.tileLevel > cam.level)
	{
		var levelDrop = (_entry.tileLevel - cam.level) * 40.0;
		sx = this.mCachedCenterX + (_entry.wx - cam.camX) * f;
		sy = this.mCachedCenterY + (cam.camY - _entry.wy + levelDrop) * f;
		boxSize = Math.max(44.0, Math.min(120.0, 56.0 / cam.uiScale));
		turnFontPx = Math.max(9.0, Math.min(48.0, 22.0 * cam.turnFontScale / cam.uiScale));
	}
	else
	{
		sx = this.mCachedCenterX + (_entry.wx - cam.camX) * f;
		sy = this.mCachedCenterY + (cam.camY - (_entry.wy + cam.offsetY)) * f;
		boxSize = Math.max(44.0, Math.min(220.0, QoL_MoraleBars.ARC_BOX_WORLD * f));
		var turnScale = _entry.turnOrder > 0 ? Math.max(0.25, 0.40 - 0.01 * _entry.turnOrder) : 0.30;
		turnFontPx = Math.max(9.0, Math.min(72.0, QoL_MoraleBars.TURN_GLYPH_H * turnScale * cam.turnFontScale * f));
	}

	var scale = boxSize * 0.01;
	var tx = sx - QoL_MoraleBars.CENTER * scale;
	var ty = sy - QoL_MoraleBars.CENTER * scale;
	var tf = 'translate3d(' + tx.toFixed(1) + 'px,' + ty.toFixed(1) + 'px,0) scale(' + scale.toFixed(4) + ')';

	if (_entry.lastTransform !== tf)
	{
		_entry.lastTransform = tf;
		_entry.rootEl.style.webkitTransform = tf;
		_entry.rootEl.style.transform = tf;
	}

	if (_entry.lastZIndex !== _entry.zIndex)
	{
		_entry.lastZIndex = _entry.zIndex;
		_entry.rootEl.style.zIndex = '' + _entry.zIndex;
	}

	if (_entry.turnOrder > 0)
	{
		var localFont = Math.max(8, Math.round(turnFontPx / scale));
		if (_entry.lastTurnFontPx !== localFont)
		{
			_entry.lastTurnFontPx = localFont;
			_entry.turnNumEl.style.fontSize = localFont + 'px';
		}
	}
};

QoL_MoraleBars.prototype.applyAllTransforms = function()
{
	var keys = Object.keys(this.mItems);
	for (var i = 0; i < keys.length; ++i)
	{
		this.applyTransform(this.mItems[keys[i]]);
	}
};

QoL_MoraleBars.prototype.setEntries = function( _entries )
{
	if (this.mContainer === null || !jQuery.isArray(_entries))
		return;

	this.mSyncRequested = false;
	this.refreshCenter();

	var keep = {};

	for (var i = 0; i < _entries.length; ++i)
	{
		var data = _entries[i];
		keep[data.id] = true;

		if (i === 0 && data.zoom !== undefined && data.zoom !== null && data.zoom > 0)
		{
			this.mCam.camX = data.camX;
			this.mCam.camY = data.camY;
			this.mCam.zoom = data.zoom;
			this.mCam.level = data.camLevel;
			this.mCam.uiScale = (data.uiScale > 0) ? data.uiScale : 1.0;
			this.mCam.offsetY = (data.offsetY !== undefined && data.offsetY !== null) ? data.offsetY : 28.0;
			this.mCam.turnFontScale = (data.turnFontScale > 0) ? data.turnFontScale : 0.8;
		}

		var entry = this.mItems[data.id];
		if (entry === undefined)
			entry = this.createEntry(data.id);

		var opacity = (data.opacity !== undefined && data.opacity !== null) ? data.opacity : 0.7;
		var iconsOpacity = (data.iconsOpacity !== undefined && data.iconsOpacity !== null) ? data.iconsOpacity : opacity;
		entry.opacity = opacity;
		entry.iconsOpacity = iconsOpacity;
		entry.wx = (data.wx !== undefined && data.wx !== null) ? data.wx : 0;
		entry.wy = (data.wy !== undefined && data.wy !== null) ? data.wy : 0;
		entry.tileLevel = (data.tileLevel !== undefined && data.tileLevel !== null) ? data.tileLevel : 0;
		entry.zIndex = (typeof data.zIndex === 'number') ? data.zIndex : 1000;
		entry.facingRight = (data.facingRight === true);
		entry.minimalMode = (data.minimalMode === true);
		entry.isMovePreview = (data.isMovePreview === true);
		entry.threatLevel = (typeof data.threatLevel === 'number') ? data.threatLevel : 0;
		entry.collateralThreat = (typeof data.collateralThreat === 'number') ? data.collateralThreat : 0;
		entry.threatHighlight = (typeof data.threatHighlight === 'number') ? data.threatHighlight : 0;
		entry.turnOffX = (typeof data.turnOffX === 'number') ? data.turnOffX : 0.0;
		entry.turnOffY = (typeof data.turnOffY === 'number') ? data.turnOffY : 0.0;
		entry.drawSvgBars = (data.drawSvgBars !== false);
		entry.chunked = (data.chunked !== false);
		entry.terrainOcclude = (typeof data.terrainOcclude === 'number') ? data.terrainOcclude : 0.0;
		entry.foliageOcclude = (typeof data.foliageOcclude === 'number') ? data.foliageOcclude : 0.0;
		entry.hp = (data.hp !== undefined && data.hp !== null && data.hp > 0) ? data.hp : 0;
		entry.capacity = (data.capacity !== undefined && data.capacity !== null && data.capacity >= 10) ? data.capacity : 120;
		entry.barLength = (data.barLength !== undefined && data.barLength !== null && data.barLength > 10) ? data.barLength : 68.0;
		entry.offsetX = (data.offsetX !== undefined && data.offsetX !== null) ? data.offsetX : 50.0;
		entry.offsetY = (data.offsetY !== undefined && data.offsetY !== null) ? data.offsetY : this.mCam.offsetY;
		entry.curvature = (data.curvature !== undefined && data.curvature !== null) ? data.curvature : 0.15;
		entry.headArmor = (data.headArmor !== undefined && data.headArmor !== null && data.headArmor > 0) ? data.headArmor : 0;
		entry.bodyArmor = (data.bodyArmor !== undefined && data.bodyArmor !== null && data.bodyArmor > 0) ? data.bodyArmor : 0;
		entry.hadHeadArmor = (data.hadHeadArmor === true) || entry.headArmor > 0;
		entry.hadBodyArmor = (data.hadBodyArmor === true) || entry.bodyArmor > 0;
		entry.headDmgAbs = (data.headDmgAbs > 0) ? data.headDmgAbs : 0;
		entry.bodyDmgAbs = (data.bodyDmgAbs > 0) ? data.bodyDmgAbs : 0;
		entry.hpDmgAbs = (data.hpDmgAbs > 0) ? data.hpDmgAbs : 0;
		entry.hpLethal = (data.hpLethal === true);
		entry.nineLivesIcon = (typeof data.nineLivesIcon === 'string') ? data.nineLivesIcon : '';
		entry.moraleBrush = (typeof data.moraleBrush === 'string') ? data.moraleBrush : '';
		entry.moraleOffX = (typeof data.moraleOffX === 'number') ? data.moraleOffX : 0.0;
		entry.moraleOffY = (typeof data.moraleOffY === 'number') ? data.moraleOffY : 0.0;
		entry.moraleScale = (typeof data.moraleScale === 'number' && data.moraleScale > 0) ? data.moraleScale : 1.0;
		entry.injuryIcons = jQuery.isArray(data.injuryIcons) ? data.injuryIcons : [];
		entry.effectIcons = jQuery.isArray(data.effectIcons) ? data.effectIcons : [];

		var prevTurnOrder = entry.turnOrder;
		var turnOrder = (data.turnOrder !== undefined && data.turnOrder !== null) ? data.turnOrder : 0;
		entry.turnOrder = turnOrder;
		entry.waited = (data.waited === true);
		entry.turnNotchFrac = (data.turnNotchFrac !== undefined && data.turnNotchFrac !== null) ? data.turnNotchFrac : -1;
		if (turnOrder > 0)
		{
			if (prevTurnOrder <= 0)
				entry.lastTurnFontPx = 0;
			var turnText = '' + turnOrder + (data.waited === true ? '*' : '');
			entry.turnNum
				.text(turnText)
				.toggleClass('qol-mb-turn-ally', data.isAllied === true)
				.toggleClass('qol-mb-turn-enemy', data.isAllied !== true)
				.css({
					display: 'block',
					opacity: opacity
				});
		}
		else
		{
			entry.turnNum.css('display', 'none');
		}

		this.renderEntryContent(entry);
		this.applyTransform(entry);
	}

	var self = this;
	Object.keys(this.mItems).forEach(function( _id )
	{
		if (!(_id in keep))
			self.removeEntry(_id);
	});
};

// Ultra-fast camera drag/zoom/movement update: applies GPU transforms across all entries
// with zero SVG rebuilds and zero layout reflows.
QoL_MoraleBars.prototype.updateCamera = function( _cam )
{
	if (this.mContainer === null || _cam === null || _cam === undefined)
		return;

	if (this.mItemCount === 0)
	{
		if (!this.mSyncRequested && this.mOnRequestSync !== null)
		{
			this.mSyncRequested = true;
			this.mOnRequestSync();
		}
		return;
	}

	if (this.mCachedCenterX <= 0 || this.mCachedCenterY <= 0)
		this.refreshCenter();

	var prevLevel = this.mCam.level;
	var prevOffsetY = this.mCam.offsetY;

	this.mCam.camX = _cam.camX;
	this.mCam.camY = _cam.camY;
	this.mCam.zoom = (_cam.zoom > 0) ? _cam.zoom : 1.0;
	this.mCam.level = _cam.level;
	this.mCam.uiScale = (_cam.uiScale > 0) ? _cam.uiScale : 1.0;
	this.mCam.offsetY = (_cam.offsetY !== undefined && _cam.offsetY !== null) ? _cam.offsetY : 28.0;
	this.mCam.turnFontScale = (_cam.turnFontScale > 0) ? _cam.turnFontScale : 0.8;

	if (this.mCam.level !== prevLevel || Math.abs(this.mCam.offsetY - prevOffsetY) > 0.05)
	{
		var allKeys = Object.keys(this.mItems);
		for (var j = 0; j < allKeys.length; ++j)
		{
			var it = this.mItems[allKeys[j]];
			it.offsetY = this.mCam.offsetY;
			if (it.moraleBrush)
				this.renderEntryContent(it);
		}
	}

	if (jQuery.isArray(_cam.moved))
	{
		for (var i = 0; i < _cam.moved.length; ++i)
		{
			var m = _cam.moved[i];
			var entry = this.mItems[m.id];
			if (entry !== undefined)
			{
				entry.wx = m.wx;
				entry.wy = m.wy;
				entry.tileLevel = m.tileLevel;
				if (typeof m.zIndex === 'number')
					entry.zIndex = m.zIndex;
				var nextFacing = (m.facingRight === true);
				if (entry.facingRight !== nextFacing)
				{
					entry.facingRight = nextFacing;
					this.renderEntryContent(entry);
				}
			}
		}
	}

	this.applyAllTransforms();
};

QoL_MoraleBars.prototype.updatePositions = function( _positions )
{
	if (this.mContainer === null || !jQuery.isArray(_positions))
		return;
	if (_positions.length > 0 && this.mItemCount === 0 && !this.mSyncRequested && this.mOnRequestSync !== null)
	{
		this.mSyncRequested = true;
		this.mOnRequestSync();
	}
};

QoL_MoraleBars.prototype.clear = function()
{
	var self = this;
	Object.keys(this.mItems).forEach(function( _id )
	{
		self.removeEntry(_id);
	});
	this.mItemCount = 0;
	this.mSyncRequested = false;
	this.mCachedCenterX = 0;
	this.mCachedCenterY = 0;
};
