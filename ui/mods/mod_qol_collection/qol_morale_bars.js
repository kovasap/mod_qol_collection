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
		facingRight: true,
		drawSvgBars: true,
		chunked: true,
		terrainOcclude: 0.0,
		foliageOcclude: 0.0,
		hp: 0,
		capacity: 120,
		barLength: 68.0,
		offsetX: 50.0,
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

	if (value <= 0 && !hadBefore)
		return;

	var split = this.splitCapacity(value, _opts.capacity);
	var hasFill = (value > 0);
	var hasBackingLayer = (split.layers > 0);
	var fillFrac = hasFill ? Math.max(0.035, split.barVal / split.cap) : 0.0;
	var fillEnd = fStart + fSpan * fillFrac;

	var trackD = this.curvePath(_spec, rShift, fStart, fEnd);
	var activeD = hasFill ? this.curvePath(_spec, rShift, fStart, fillEnd) : null;

	// 1. Full 120-unit track with crisp thin black border (layered backing when > capacity)
	_svg.appendChild(this.makeSvgEl('path', {
		d: trackD,
		fill: 'none',
		stroke: '#000000',
		'stroke-opacity': hasBackingLayer ? '0.94' : '0.88',
		'stroke-width': (strokeW + 2.2).toFixed(2),
		'stroke-linecap': 'round'
	}));
	_svg.appendChild(this.makeSvgEl('path', {
		d: trackD,
		fill: 'none',
		stroke: hasBackingLayer ? _opts.backingColor : 'rgba(18, 14, 12, 0.48)',
		'stroke-width': strokeW.toFixed(2),
		'stroke-linecap': 'round'
	}));

	if (!hasFill)
		return;

	// 2. Active draining curved bar with thin black border
	_svg.appendChild(this.makeSvgEl('path', {
		d: activeD,
		fill: 'none',
		stroke: '#000000',
		'stroke-opacity': '0.95',
		'stroke-width': (strokeW + 2.0).toFixed(2),
		'stroke-linecap': 'round'
	}));
	_svg.appendChild(this.makeSvgEl('path', {
		d: activeD,
		fill: 'none',
		stroke: hasBackingLayer ? _opts.topFillColor : _opts.fillColor,
		'stroke-width': strokeW.toFixed(2),
		'stroke-linecap': 'round'
	}));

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
			var fullDmgPath = this.makeSvgEl('path', {
				d: trackD,
				fill: 'none',
				stroke: _opts.dmgColor,
				'stroke-width': (strokeW + 0.2).toFixed(2),
				'stroke-linecap': 'round'
			});
			if (_opts.blinkDmg)
				fullDmgPath.setAttribute('class', 'qol-mb-dmg-blinking');
			_svg.appendChild(fullDmgPath);
		}
		else
		{
			if (fillEnd > previewStart + 0.002)
			{
				var dmgD = this.curvePath(_spec, rShift, previewStart, fillEnd);
				var dmgPath = this.makeSvgEl('path', {
					d: dmgD,
					fill: 'none',
					stroke: _opts.dmgColor,
					'stroke-width': (strokeW + 0.2).toFixed(2),
					'stroke-linecap': 'round'
				});
				if (_opts.blinkDmg)
					dmgPath.setAttribute('class', 'qol-mb-dmg-blinking');
				_svg.appendChild(dmgPath);
			}

			if (breaksLayer && hasBackingLayer && fillEnd < fEnd - 0.005)
			{
				var spillStart = (split.layers - afterSplit.layers >= 2)
					? fillEnd
					: Math.max(fillEnd, fStart + fSpan * (afterSplit.barVal / split.cap));
				if (fEnd > spillStart + 0.002)
				{
					var spillD = this.curvePath(_spec, rShift, spillStart, fEnd);
					var spillPath = this.makeSvgEl('path', {
						d: spillD,
						fill: 'none',
						stroke: _opts.dmgColor,
						'stroke-opacity': '0.72',
						'stroke-width': (strokeW + 0.1).toFixed(2),
						'stroke-linecap': 'round'
					});
					if (_opts.blinkDmg)
						spillPath.setAttribute('class', 'qol-mb-dmg-blinking');
					_svg.appendChild(spillPath);
				}
			}
		}
	}
};

QoL_MoraleBars.prototype.renderTurnNotch = function( _entry, _spec, _clipBottomY )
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
	// Place a crisp yellow dot tucked along the inner side of the Health bar (clear of the red health fill)
	var pt = this.curvePoint(_spec, -6.0, f);
	if (_clipBottomY !== undefined && pt.y > _clipBottomY)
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
	var sig = pt.x.toFixed(1) + ',' + pt.y.toFixed(1) + '|' + Math.round(op * 100);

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

		svg.appendChild(this.makeSvgEl('circle', {
			cx: pt.x.toFixed(2),
			cy: pt.y.toFixed(2),
			r: '2.6',
			fill: '#ffd836',
			stroke: '#000000',
			'stroke-width': '1.4'
		}));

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
QoL_MoraleBars.prototype.renderCurvedIconColumn = function( _container, _sigProp, _entry, _spec, _icons, _radialShift, _minFrac, _clipBottomY )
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
	var arcHeight = _spec.halfH * 2.0;
	var sz = (count <= 4) ? 17 : ((count <= 6) ? 15 : 13);
	var startFrac = _minFrac;
	var maxFrac = 0.96;
	var idealStep = (sz + 1.5) / arcHeight;
	var stepFrac = (count <= 1) ? 0.0 : Math.min(idealStep, (maxFrac - startFrac) / (count - 1));

	var iconOp = _entry.iconsOpacity;
	var clipKey = (_clipBottomY !== undefined && _clipBottomY < 9000) ? Math.round(_clipBottomY) : 9999;
	var sig = [
		icons.join(','),
		_spec.isLeft ? 'L' : 'R',
		_spec.apexX.toFixed(1),
		_spec.halfH.toFixed(1),
		_spec.straight ? 'S' : _spec.baseR.toFixed(1),
		_radialShift.toFixed(1),
		startFrac.toFixed(2),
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
			var frac = Math.min(maxFrac, startFrac + k * stepFrac);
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

	// Position turn order number directly above the top of the current bar length
	var topY = QoL_MoraleBars.CENTER - spec.halfH;
	_entry.turnNum.css('bottom', (QoL_MoraleBars.CANVAS_SIZE - topY + 4) + 'px');

	// Terrain height-level ridge clipping (cuts off bottom fraction sitting behind a taller southern hill)
	var clipBottomY = (_entry.terrainOcclude > 0.01)
		? (topY + (1.0 - _entry.terrainOcclude) * (spec.halfH * 2.0))
		: 9999;

	var svgSig = _entry.drawSvgBars ? [
		'SVG',
		_entry.chunked ? 'C' : 'S',
		isLeft ? 'L' : 'R',
		_entry.capacity,
		Math.round(_entry.barLength * 10),
		Math.round(_entry.offsetX * 10),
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
		Math.round(_entry.terrainOcclude * 100)
	].join('|') : 'WORLD';

	if (_entry.svgSig !== svgSig)
	{
		_entry.svgSig = svgSig;
		_entry.svgHost.empty();

		if (_entry.drawSvgBars)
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
			svg.style.opacity = '' + _entry.opacity;

			var targetGroup = svg;
			if (_entry.terrainOcclude > 0.01)
			{
				var clipId = 'qol-mb-tc-' + _entry.id;
				var defs = this.makeSvgEl('defs', null);
				var clipPath = this.makeSvgEl('clipPath', { id: clipId });
				clipPath.appendChild(this.makeSvgEl('rect', {
					x: '0',
					y: '0',
					width: '' + cs,
					height: Math.max(0, clipBottomY).toFixed(2)
				}));
				defs.appendChild(clipPath);
				svg.appendChild(defs);
				targetGroup = this.makeSvgEl('g', { 'clip-path': 'url(#' + clipId + ')' });
				svg.appendChild(targetGroup);
			}

			// Outer arc (outside Health): Head Armor top half + gap + Body Armor bottom half
			this.renderArcSection(targetGroup, spec, {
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
				isLethal: false
			});

			this.renderArcSection(targetGroup, spec, {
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
				isLethal: false
			});

			// Inner arc: Health (full curve; deeper crimson backing when > capacity)
			this.renderArcSection(targetGroup, spec, {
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
				isLethal: _entry.hpLethal
			});

			_entry.svgHost[0].appendChild(svg);
		}
	}

	this.renderTurnNotch(_entry, spec, clipBottomY);
	var hasNineLives = this.renderNineLives(_entry, spec, clipBottomY);

	// 1. Injuries & bleeding column curved along the INSIDE of the Health bar (between Health bar and character)
	var injStartFrac = hasNineLives ? 0.24 : 0.08;
	this.renderCurvedIconColumn(_entry.injuryCol, 'injurySig', _entry, spec, _entry.injuryIcons, -14.0, injStartFrac, clipBottomY);

	// 2. Active status effects column curved along the OUTSIDE of the Armor bar
	var hasAnyArmorBar = (_entry.headArmor > 0 || _entry.hadHeadArmor || _entry.bodyArmor > 0 || _entry.hadBodyArmor);
	var effectShift = hasAnyArmorBar ? (QoL_MoraleBars.ARMOR_SHIFT + 13.5) : 13.5;
	this.renderCurvedIconColumn(_entry.effectCol, 'effectSig', _entry, spec, _entry.effectIcons, effectShift, 0.08, clipBottomY);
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
		entry.facingRight = (data.facingRight === true);
		entry.drawSvgBars = (data.drawSvgBars !== false);
		entry.chunked = (data.chunked !== false);
		entry.terrainOcclude = (typeof data.terrainOcclude === 'number') ? data.terrainOcclude : 0.0;
		entry.foliageOcclude = (typeof data.foliageOcclude === 'number') ? data.foliageOcclude : 0.0;
		entry.hp = (data.hp !== undefined && data.hp !== null && data.hp > 0) ? data.hp : 0;
		entry.capacity = (data.capacity !== undefined && data.capacity !== null && data.capacity >= 10) ? data.capacity : 120;
		entry.barLength = (data.barLength !== undefined && data.barLength !== null && data.barLength > 10) ? data.barLength : 68.0;
		entry.offsetX = (data.offsetX !== undefined && data.offsetX !== null) ? data.offsetX : 50.0;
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
		entry.injuryIcons = jQuery.isArray(data.injuryIcons) ? data.injuryIcons : [];
		entry.effectIcons = jQuery.isArray(data.effectIcons) ? data.effectIcons : [];

		var turnOrder = (data.turnOrder !== undefined && data.turnOrder !== null) ? data.turnOrder : 0;
		entry.turnOrder = turnOrder;
		entry.turnNotchFrac = (data.turnNotchFrac !== undefined && data.turnNotchFrac !== null) ? data.turnNotchFrac : -1;
		if (turnOrder > 0)
		{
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

	this.mCam.camX = _cam.camX;
	this.mCam.camY = _cam.camY;
	this.mCam.zoom = (_cam.zoom > 0) ? _cam.zoom : 1.0;
	this.mCam.level = _cam.level;
	this.mCam.uiScale = (_cam.uiScale > 0) ? _cam.uiScale : 1.0;
	this.mCam.offsetY = (_cam.offsetY !== undefined && _cam.offsetY !== null) ? _cam.offsetY : 28.0;
	this.mCam.turnFontScale = (_cam.turnFontScale > 0) ? _cam.turnFontScale : 0.8;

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
