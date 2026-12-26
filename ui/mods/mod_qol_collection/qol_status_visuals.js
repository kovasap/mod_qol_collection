"use strict";

// Renders persistent, diegetic on-character SVG & CSS-animated status visuals
// for combat effects that lack persistent on-model sprites in Vanilla, Reforged,
// and Hardened.
//
// Zero-lag GPU camera pan/zoom: fixed 220x220 local SVG canvas centered at
// (110, 110) anchored to torso center (wx, wy + 28), positioned & scaled purely
// via translate3d() + scale() with zero DOM/SVG rebuilds on pan/zoom.
var QoL_StatusVisuals = function( _onRequestSync )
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
		uiScale: 1.0
	};
	this.mResizeHandler = null;
};

QoL_StatusVisuals.SVG_NS = 'http://www.w3.org/2000/svg';
QoL_StatusVisuals.CANVAS_SIZE = 220;
QoL_StatusVisuals.CENTER = 110.0;
QoL_StatusVisuals.TORSO_OFFSET_Y = 28.0;

QoL_StatusVisuals.prototype.refreshCenter = function()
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

QoL_StatusVisuals.prototype.create = function( _parentDiv )
{
	var self = this;
	this.mContainer = $('<div class="qol-status-visuals-overlay no-pointer-events"/>').css({
		position: 'absolute',
		top: '0px',
		left: '0px',
		width: '100%',
		height: '100%',
		'pointer-events': 'none'
	});
	// Prepend so tactical HUD panels, tooltips, and bars draw above on-character effects.
	_parentDiv.prepend(this.mContainer);

	this.mResizeHandler = function()
	{
		self.refreshCenter();
		self.applyAllTransforms();
	};
	$(window).on('resize.qolsv', this.mResizeHandler);
};

QoL_StatusVisuals.prototype.destroy = function()
{
	if (this.mResizeHandler !== null)
	{
		$(window).off('resize.qolsv', this.mResizeHandler);
		this.mResizeHandler = null;
	}
	this.clear();
	if (this.mContainer !== null)
	{
		this.mContainer.remove();
		this.mContainer = null;
	}
};

QoL_StatusVisuals.prototype.makeSvgEl = function( _tag, _attrs )
{
	var el = document.createElementNS(QoL_StatusVisuals.SVG_NS, _tag);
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

QoL_StatusVisuals.prototype.createEntry = function( _id )
{
	var px = QoL_StatusVisuals.CANVAS_SIZE + 'px';
	var root = $('<div class="qol-sv-root no-pointer-events"/>').css({
		position: 'absolute',
		top: '0px',
		left: '0px',
		width: px,
		height: px,
		display: 'block',
		overflow: 'visible',
		'-webkit-transform-origin': '0 0',
		'transform-origin': '0 0',
		'pointer-events': 'none'
	});

	this.mContainer.append(root);

	var entry = {
		id: _id,
		root: root,
		rootEl: root[0],
		wx: 0,
		wy: 0,
		tileLevel: 0,
		facingRight: true,
		opacity: 0.9,
		data: null,
		lastSig: '',
		lastTransform: '',
		lastVisible: true
	};

	this.mItems[_id] = entry;
	++this.mItemCount;
	return entry;
};

QoL_StatusVisuals.prototype.removeEntry = function( _id )
{
	var entry = this.mItems[_id];
	if (entry === undefined)
		return;
	entry.root.remove();
	delete this.mItems[_id];
	if (this.mItemCount > 0)
		--this.mItemCount;
};

// Helper: append an outlined vector path (dark halo underneath, vivid stroke on top)
QoL_StatusVisuals.prototype.addOutlinedPath = function( _parent, _d, _stroke, _width, _haloColor, _haloExtra, _fill )
{
	var fill = _fill || 'none';
	if (_haloColor)
	{
		_parent.appendChild(this.makeSvgEl('path', {
			d: _d,
			fill: fill,
			stroke: _haloColor,
			'stroke-width': (_width + (_haloExtra || 2.0)).toFixed(2),
			'stroke-linecap': 'round',
			'stroke-linejoin': 'round'
		}));
	}
	_parent.appendChild(this.makeSvgEl('path', {
		d: _d,
		fill: fill,
		stroke: _stroke,
		'stroke-width': _width.toFixed(2),
		'stroke-linecap': 'round',
		'stroke-linejoin': 'round'
	}));
};

// 1. Staggered: curved impact recoil arcs behind the tilted head/shoulder
QoL_StatusVisuals.prototype.drawStaggered = function( _svg, _dir )
{
	var g = this.makeSvgEl('g', { 'class': 'qol-sv-recoil' });
	var cx = QoL_StatusVisuals.CENTER;
	var arcs = [
		{ x1: -21, y1: 72, qx: -31, qy: 80, x2: -24, y2: 91, w: 2.3 },
		{ x1: -28, y1: 68, qx: -39, qy: 79, x2: -31, y2: 94, w: 1.9 },
		{ x1: -34, y1: 75, qx: -43, qy: 84, x2: -37, y2: 95, w: 1.4 }
	];
	for (var i = 0; i < arcs.length; ++i)
	{
		var a = arcs[i];
		var d = 'M ' + (cx + _dir * a.x1).toFixed(1) + ' ' + a.y1
			+ ' Q ' + (cx + _dir * a.qx).toFixed(1) + ' ' + a.qy
			+ ' ' + (cx + _dir * a.x2).toFixed(1) + ' ' + a.y2;
		this.addOutlinedPath(g, d, (i === 0 ? '#fff2cc' : '#f2c76e'), a.w, '#2b1606', 1.8);
	}
	_svg.appendChild(g);
};

// 2. Overwhelmed: 1..5 inward-pointing orange-red pressure chevrons around upper torso/shoulders
QoL_StatusVisuals.prototype.drawOverwhelmed = function( _svg, _dir, _count )
{
	var g = this.makeSvgEl('g', { 'class': 'qol-sv-pulse-in' });
	var cx = QoL_StatusVisuals.CENTER;
	var slots = [
		{ x: 29, y: 98, ang: 180 },
		{ x: -29, y: 98, ang: 0 },
		{ x: 25, y: 80, ang: 145 },
		{ x: -25, y: 80, ang: 35 },
		{ x: 30, y: 115, ang: 205 }
	];
	var n = Math.max(1, Math.min(5, _count));
	for (var i = 0; i < n; ++i)
	{
		var s = slots[i];
		var px = cx + _dir * s.x;
		var py = s.y;
		var rot = (_dir > 0) ? s.ang : (180 - s.ang);
		var cg = this.makeSvgEl('g', {
			transform: 'translate(' + px.toFixed(1) + ',' + py.toFixed(1) + ') rotate(' + rot + ')'
		});
		// Sharp inward chevron pointing along +X
		cg.appendChild(this.makeSvgEl('polygon', {
			points: '-5,-5.5 3.5,0 -5,5.5 -2,0',
			fill: '#ff5222',
			stroke: '#2e0803',
			'stroke-width': '1.35',
			'stroke-linejoin': 'round'
		}));
		cg.appendChild(this.makeSvgEl('polyline', {
			points: '-3,-2.5 1.2,0 -3,2.5',
			fill: 'none',
			stroke: '#ffd573',
			'stroke-width': '0.95',
			'stroke-linecap': 'round'
		}));
		g.appendChild(cg);
	}
	_svg.appendChild(g);
};

// 3a. Goblin Poison: rising hazy yellow-green vapor wisps
QoL_StatusVisuals.prototype.drawGoblinPoison = function( _svg, _dir )
{
	var cx = QoL_StatusVisuals.CENTER;
	var wisps = [
		{ x: -16, y: 102, cls: 'qol-sv-rise-1' },
		{ x: 14, y: 98, cls: 'qol-sv-rise-2' },
		{ x: 0, y: 106, cls: 'qol-sv-rise-3' }
	];
	for (var i = 0; i < wisps.length; ++i)
	{
		var w = wisps[i];
		var g = this.makeSvgEl('g', { 'class': w.cls });
		var bx = cx + _dir * w.x;
		var by = w.y;
		var d = 'M ' + bx.toFixed(1) + ' ' + by
			+ ' C ' + (bx - 5).toFixed(1) + ' ' + (by - 7)
			+ ' ' + (bx + 5).toFixed(1) + ' ' + (by - 14)
			+ ' ' + (bx - 1).toFixed(1) + ' ' + (by - 22);
		this.addOutlinedPath(g, d, '#c8f03a', 2.4, '#243806', 1.8);
		g.appendChild(this.makeSvgEl('circle', {
			cx: (bx - 1).toFixed(1),
			cy: (by - 23).toFixed(1),
			r: '2.4',
			fill: '#dfff66',
			'fill-opacity': '0.82',
			stroke: '#243806',
			'stroke-width': '0.9'
		}));
		_svg.appendChild(g);
	}
};

// 3b. Spider Poison: thick dripping dark-green venom droplets
QoL_StatusVisuals.prototype.drawSpiderPoison = function( _svg, _dir )
{
	var cx = QoL_StatusVisuals.CENTER;
	var drops = [
		{ x: 17, y: 100, cls: 'qol-sv-drip-1' },
		{ x: -17, y: 104, cls: 'qol-sv-drip-2' },
		{ x: 6, y: 108, cls: 'qol-sv-drip-3' }
	];
	for (var i = 0; i < drops.length; ++i)
	{
		var dr = drops[i];
		var g = this.makeSvgEl('g', { 'class': dr.cls });
		var bx = cx + _dir * dr.x;
		var by = dr.y;
		var d = 'M ' + bx.toFixed(1) + ' ' + (by - 5)
			+ ' C ' + (bx + 3.4).toFixed(1) + ' ' + (by + 0.5)
			+ ' ' + (bx + 3.0).toFixed(1) + ' ' + (by + 5)
			+ ' ' + bx.toFixed(1) + ' ' + (by + 5.2)
			+ ' C ' + (bx - 3.0).toFixed(1) + ' ' + (by + 5)
			+ ' ' + (bx - 3.4).toFixed(1) + ' ' + (by + 0.5)
			+ ' ' + bx.toFixed(1) + ' ' + (by - 5) + ' Z';
		g.appendChild(this.makeSvgEl('path', {
			d: d,
			fill: '#23cc42',
			stroke: '#0a3312',
			'stroke-width': '1.25'
		}));
		g.appendChild(this.makeSvgEl('circle', {
			cx: (bx - 0.9).toFixed(1),
			cy: (by + 1.5).toFixed(1),
			r: '1.0',
			fill: '#a6ff9e'
		}));
		_svg.appendChild(g);
	}
};

// 4. Bleeding: falling glossy crimson blood teardrops scaled by stack count
QoL_StatusVisuals.prototype.drawBleeding = function( _svg, _dir, _stacks )
{
	var cx = QoL_StatusVisuals.CENTER;
	var drops = [
		{ x: -11, y: 105, cls: 'qol-sv-drip-1', s: 1.0 },
		{ x: 11, y: 108, cls: 'qol-sv-drip-2', s: 0.95 },
		{ x: -2, y: 114, cls: 'qol-sv-drip-3', s: 1.08 },
		{ x: -17, y: 112, cls: 'qol-sv-drip-4', s: 0.9 },
		{ x: 16, y: 103, cls: 'qol-sv-drip-2', s: 1.05 }
	];
	var count = Math.max(2, Math.min(5, _stacks + 1));
	for (var i = 0; i < count; ++i)
	{
		var dr = drops[i];
		var g = this.makeSvgEl('g', { 'class': dr.cls });
		var bx = cx + _dir * dr.x;
		var by = dr.y;
		var r = 3.0 * dr.s;
		var d = 'M ' + bx.toFixed(1) + ' ' + (by - r * 1.75).toFixed(1)
			+ ' C ' + (bx + r * 1.05).toFixed(1) + ' ' + (by + r * 0.1).toFixed(1)
			+ ' ' + (bx + r * 0.95).toFixed(1) + ' ' + (by + r * 1.55).toFixed(1)
			+ ' ' + bx.toFixed(1) + ' ' + (by + r * 1.65).toFixed(1)
			+ ' C ' + (bx - r * 0.95).toFixed(1) + ' ' + (by + r * 1.55).toFixed(1)
			+ ' ' + (bx - r * 1.05).toFixed(1) + ' ' + (by + r * 0.1).toFixed(1)
			+ ' ' + bx.toFixed(1) + ' ' + (by - r * 1.75).toFixed(1) + ' Z';
		g.appendChild(this.makeSvgEl('path', {
			d: d,
			fill: '#e61717',
			stroke: '#3b0404',
			'stroke-width': '1.15'
		}));
		g.appendChild(this.makeSvgEl('circle', {
			cx: (bx - 0.8).toFixed(1),
			cy: (by + 1.0).toFixed(1),
			r: '0.85',
			fill: '#ff9a9a'
		}));
		_svg.appendChild(g);
	}
};

// 5. Shellshocked: pulsing concentric acoustic shockwave arcs beside both ears
QoL_StatusVisuals.prototype.drawShellshocked = function( _svg )
{
	var g = this.makeSvgEl('g', { 'class': 'qol-sv-ring-pulse' });
	var cx = QoL_StatusVisuals.CENTER;
	var sides = [-1, 1];
	for (var i = 0; i < 2; ++i)
	{
		var s = sides[i];
		var d1 = 'M ' + (cx + s * 17).toFixed(1) + ' 70 Q ' + (cx + s * 23).toFixed(1) + ' 78 ' + (cx + s * 17).toFixed(1) + ' 86';
		var d2 = 'M ' + (cx + s * 22).toFixed(1) + ' 67 Q ' + (cx + s * 30).toFixed(1) + ' 78 ' + (cx + s * 22).toFixed(1) + ' 89';
		this.addOutlinedPath(g, d1, '#f5e29e', 2.0, '#2e2208', 1.5);
		this.addOutlinedPath(g, d2, '#e3c46b', 1.5, '#2e2208', 1.3);
	}
	_svg.appendChild(g);
};

// 6. Debilitated: cracked-sword debuff glyph near the weapon arm
QoL_StatusVisuals.prototype.drawDebilitated = function( _svg, _dir )
{
	var cx = QoL_StatusVisuals.CENTER + _dir * 29;
	var cy = 104;
	var g = this.makeSvgEl('g', { 'class': 'qol-sv-float' });
	var inner = this.makeSvgEl('g', {
		transform: 'translate(' + cx.toFixed(1) + ',' + cy + ') rotate(' + (_dir > 0 ? 18 : -18) + ')'
	});
	// Upper snapped blade half (offset slightly)
	inner.appendChild(this.makeSvgEl('polygon', {
		points: '1,-11 3.6,-7.5 2.5,-2 -0.2,-3.2 1.2,-0.5 -1.4,-2 -1.2,-7.5',
		fill: '#d4dce6',
		stroke: '#1e1010',
		'stroke-width': '1.2',
		'stroke-linejoin': 'round'
	}));
	// Lower blade + crossguard + pommel
	inner.appendChild(this.makeSvgEl('polygon', {
		points: '-2,1.5 1.8,0.2 1.8,5.5 -2,5.5',
		fill: '#a9b4c2',
		stroke: '#1e1010',
		'stroke-width': '1.15',
		'stroke-linejoin': 'round'
	}));
	inner.appendChild(this.makeSvgEl('rect', {
		x: '-5.2', y: '5.2', width: '10.4', height: '2.2', rx: '0.8',
		fill: '#c98838', stroke: '#1e1010', 'stroke-width': '1.0'
	}));
	inner.appendChild(this.makeSvgEl('rect', {
		x: '-1.3', y: '7.4', width: '2.6', height: '4.2', rx: '0.7',
		fill: '#6e4226', stroke: '#1e1010', 'stroke-width': '0.9'
	}));
	// Glowing crimson crack flash between the two halves
	inner.appendChild(this.makeSvgEl('path', {
		d: 'M -3.5 0.2 L 0.2 -1.4 L 3.8 -0.2',
		fill: 'none',
		stroke: '#ff3d3d',
		'stroke-width': '1.6',
		'stroke-linecap': 'round'
	}));
	g.appendChild(inner);
	_svg.appendChild(g);
};

// 7a. Taunted: pulsing crimson aggro exclamation mark above front brow
QoL_StatusVisuals.prototype.drawTaunted = function( _svg, _dir )
{
	var x = QoL_StatusVisuals.CENTER + _dir * 19;
	var g = this.makeSvgEl('g', { 'class': 'qol-sv-aggro' });
	g.appendChild(this.makeSvgEl('polygon', {
		points: (x - 2.6).toFixed(1) + ',54 ' + (x + 2.6).toFixed(1) + ',54 ' + (x + 1.4).toFixed(1) + ',66 ' + (x - 1.4).toFixed(1) + ',66',
		fill: '#ff2b2b',
		stroke: '#290303',
		'stroke-width': '1.5',
		'stroke-linejoin': 'round'
	}));
	g.appendChild(this.makeSvgEl('circle', {
		cx: x.toFixed(1),
		cy: '70.5',
		r: '2.2',
		fill: '#ff2b2b',
		stroke: '#290303',
		'stroke-width': '1.35'
	}));
	_svg.appendChild(g);
};

// 7b. Taunting: bold crimson shield-ring around the character's baseplate
QoL_StatusVisuals.prototype.drawTaunting = function( _svg )
{
	var g = this.makeSvgEl('g', { 'class': 'qol-sv-pulse-slow' });
	var cx = QoL_StatusVisuals.CENTER;
	g.appendChild(this.makeSvgEl('ellipse', {
		cx: cx, cy: '140', rx: '35.5', ry: '13.2',
		fill: 'none', stroke: '#330404', 'stroke-width': '4.6', 'stroke-opacity': '0.85'
	}));
	g.appendChild(this.makeSvgEl('ellipse', {
		cx: cx, cy: '140', rx: '35.5', ry: '13.2',
		fill: 'none', stroke: '#e82525', 'stroke-width': '2.4'
	}));
	// Cardinal shield pips
	var ticks = [
		[cx - 35.5, 140, cx - 39.5, 140],
		[cx + 35.5, 140, cx + 39.5, 140],
		[cx, 126.8, cx, 123.5],
		[cx, 153.2, cx, 156.5]
	];
	for (var i = 0; i < ticks.length; ++i)
	{
		var t = ticks[i];
		g.appendChild(this.makeSvgEl('line', {
			x1: t[0], y1: t[1], x2: t[2], y2: t[3],
			stroke: '#ff7066', 'stroke-width': '2.0', 'stroke-linecap': 'round'
		}));
	}
	_svg.appendChild(g);
};

// 8. Riposte (1=silver) / Return Favor (2=gold) / Rebuke (3=crimson-silver): glinting crossed blades
QoL_StatusVisuals.prototype.drawRiposte = function( _svg, _dir, _kind )
{
	var cx = QoL_StatusVisuals.CENTER + _dir * 27;
	var cy = 87;
	var mainCol = (_kind === 2) ? '#ffd859' : ((_kind === 3) ? '#ff596a' : '#e6f0ff');
	var edgeCol = (_kind === 2) ? '#fff5c4' : ((_kind === 3) ? '#f0f4ff' : '#ffffff');
	var darkCol = (_kind === 2) ? '#3b2604' : ((_kind === 3) ? '#36060b' : '#132033');

	var g = this.makeSvgEl('g', { 'class': 'qol-sv-glint' });
	var inner = this.makeSvgEl('g', {
		transform: 'translate(' + cx.toFixed(1) + ',' + cy + ')'
	});
	// Crossed metallic blades
	this.addOutlinedPath(inner, 'M -8 7 L 8 -7', mainCol, 2.5, darkCol, 1.8);
	this.addOutlinedPath(inner, 'M 8 7 L -8 -7', (_kind === 3 ? '#dce8ff' : mainCol), 2.5, darkCol, 1.8);
	// Hilts
	inner.appendChild(this.makeSvgEl('line', { x1: '-9.5', y1: '4.5', x2: '-5.5', y2: '8.5', stroke: '#c9983a', 'stroke-width': '1.9', 'stroke-linecap': 'round' }));
	inner.appendChild(this.makeSvgEl('line', { x1: '9.5', y1: '4.5', x2: '5.5', y2: '8.5', stroke: '#c9983a', 'stroke-width': '1.9', 'stroke-linecap': 'round' }));
	// 4-point steel star glint at intersection
	inner.appendChild(this.makeSvgEl('polygon', {
		points: '0,-6.5 1.4,-1.4 6.5,0 1.4,1.4 0,6.5 -1.4,1.4 -6.5,0 -1.4,-1.4',
		fill: edgeCol
	}));
	g.appendChild(inner);
	_svg.appendChild(g);
};

// 9. Indomitable: heavy bronze/gold iron fortress brackets framing the baseplate & lower shoulders
QoL_StatusVisuals.prototype.drawIndomitable = function( _svg )
{
	var cx = QoL_StatusVisuals.CENTER;
	var g = this.makeSvgEl('g', {});
	var sides = [-1, 1];
	for (var i = 0; i < 2; ++i)
	{
		var s = sides[i];
		var d = 'M ' + (cx + s * 25).toFixed(1) + ' 99'
			+ ' L ' + (cx + s * 34).toFixed(1) + ' 103'
			+ ' L ' + (cx + s * 36).toFixed(1) + ' 136'
			+ ' L ' + (cx + s * 24).toFixed(1) + ' 144';
		this.addOutlinedPath(g, d, '#e0a938', 3.4, '#291704', 2.4);
		// Inner gold bevel highlight
		g.appendChild(this.makeSvgEl('path', {
			d: 'M ' + (cx + s * 33.4).toFixed(1) + ' 105 L ' + (cx + s * 35.2).toFixed(1) + ' 134',
			fill: 'none', stroke: '#fff0b3', 'stroke-width': '1.15', 'stroke-linecap': 'round'
		}));
		// Rivet studs
		g.appendChild(this.makeSvgEl('circle', { cx: (cx + s * 34.4).toFixed(1), cy: '112', r: '1.5', fill: '#fff0b3', stroke: '#291704', 'stroke-width': '0.7' }));
		g.appendChild(this.makeSvgEl('circle', { cx: (cx + s * 35.4).toFixed(1), cy: '129', r: '1.5', fill: '#fff0b3', stroke: '#291704', 'stroke-width': '0.7' }));
	}
	_svg.appendChild(g);
};

// 10. Adrenaline: rising amber/cyan speed streak lines
QoL_StatusVisuals.prototype.drawAdrenaline = function( _svg )
{
	var cx = QoL_StatusVisuals.CENTER;
	var streaks = [
		{ x: -24, y: 120, len: 20, col: '#52f0ff', cls: 'qol-sv-speed-1' },
		{ x: 24, y: 116, len: 22, col: '#ffd24d', cls: 'qol-sv-speed-2' },
		{ x: -31, y: 106, len: 16, col: '#ffd24d', cls: 'qol-sv-speed-3' },
		{ x: 31, y: 108, len: 17, col: '#52f0ff', cls: 'qol-sv-speed-1' }
	];
	for (var i = 0; i < streaks.length; ++i)
	{
		var st = streaks[i];
		var g = this.makeSvgEl('g', { 'class': st.cls });
		var x = cx + st.x;
		var d = 'M ' + x + ' ' + st.y + ' L ' + x + ' ' + (st.y - st.len);
		this.addOutlinedPath(g, d, st.col, 2.2, '#0c2430', 1.6);
		// Arrow tip at top of streak
		g.appendChild(this.makeSvgEl('polygon', {
			points: x + ',' + (st.y - st.len - 4) + ' ' + (x - 2.6) + ',' + (st.y - st.len + 1) + ' ' + (x + 2.6) + ',' + (st.y - st.len + 1),
			fill: st.col
		}));
		_svg.appendChild(g);
	}
};

// 11. Killing Frenzy: flickering crimson & amber battle embers around shoulders
QoL_StatusVisuals.prototype.drawKillingFrenzy = function( _svg, _dir )
{
	var cx = QoL_StatusVisuals.CENTER;
	var embers = [
		{ x: -20, y: 104, col: '#ff421f', cls: 'qol-sv-ember-1', r: 2.8 },
		{ x: 21, y: 99, col: '#ffae2b', cls: 'qol-sv-ember-2', r: 2.6 },
		{ x: 13, y: 84, col: '#ffe26a', cls: 'qol-sv-ember-3', r: 2.2 },
		{ x: -13, y: 88, col: '#ff5a26', cls: 'qol-sv-ember-2', r: 2.3 },
		{ x: 27, y: 112, col: '#ff331a', cls: 'qol-sv-ember-1', r: 2.4 }
	];
	for (var i = 0; i < embers.length; ++i)
	{
		var em = embers[i];
		var g = this.makeSvgEl('g', { 'class': em.cls });
		var ex = cx + _dir * em.x;
		var ey = em.y;
		var r = em.r;
		g.appendChild(this.makeSvgEl('polygon', {
			points: ex.toFixed(1) + ',' + (ey - r * 1.4).toFixed(1)
				+ ' ' + (ex + r).toFixed(1) + ',' + ey.toFixed(1)
				+ ' ' + ex.toFixed(1) + ',' + (ey + r * 1.1).toFixed(1)
				+ ' ' + (ex - r).toFixed(1) + ',' + ey.toFixed(1),
			fill: em.col,
			stroke: '#360702',
			'stroke-width': '0.9'
		}));
		_svg.appendChild(g);
	}
};

// 12. Dodge: subtle wind-streak afterimage trailing behind the shoulders
QoL_StatusVisuals.prototype.drawDodge = function( _svg, _dir )
{
	var g = this.makeSvgEl('g', { 'class': 'qol-sv-wind' });
	var cx = QoL_StatusVisuals.CENTER;
	var streaks = [
		{ x1: -16, y1: 86, x2: -33, y2: 83, w: 1.7, op: 0.72 },
		{ x1: -18, y1: 95, x2: -37, y2: 94, w: 1.9, op: 0.80 },
		{ x1: -17, y1: 105, x2: -32, y2: 107, w: 1.5, op: 0.65 }
	];
	for (var i = 0; i < streaks.length; ++i)
	{
		var st = streaks[i];
		var mx = (st.x1 + st.x2) * 0.5;
		var my = (st.y1 + st.y2) * 0.5 - 2.0;
		var d = 'M ' + (cx + _dir * st.x1).toFixed(1) + ' ' + st.y1
			+ ' Q ' + (cx + _dir * mx).toFixed(1) + ' ' + my.toFixed(1)
			+ ' ' + (cx + _dir * st.x2).toFixed(1) + ' ' + st.y2;
		g.appendChild(this.makeSvgEl('path', {
			d: d,
			fill: 'none',
			stroke: '#162838',
			'stroke-width': (st.w + 1.4).toFixed(2),
			'stroke-opacity': (st.op * 0.65).toFixed(2),
			'stroke-linecap': 'round'
		}));
		g.appendChild(this.makeSvgEl('path', {
			d: d,
			fill: 'none',
			stroke: '#d6f0ff',
			'stroke-width': st.w.toFixed(2),
			'stroke-opacity': st.op.toFixed(2),
			'stroke-linecap': 'round'
		}));
	}
	_svg.appendChild(g);
};

// 13. Hooked Shield: crisp red X stamped near the pulled-out shield
QoL_StatusVisuals.prototype.drawHookedShield = function( _svg, _dir )
{
	var x = QoL_StatusVisuals.CENTER + _dir * 27;
	var y = 118;
	var g = this.makeSvgEl('g', {});
	this.addOutlinedPath(g, 'M ' + (x - 7).toFixed(1) + ' ' + (y - 7) + ' L ' + (x + 7).toFixed(1) + ' ' + (y + 7), '#ff2e2e', 3.0, '#290303', 2.0);
	this.addOutlinedPath(g, 'M ' + (x + 7).toFixed(1) + ' ' + (y - 7) + ' L ' + (x - 7).toFixed(1) + ' ' + (y + 7), '#ff2e2e', 3.0, '#290303', 2.0);
	_svg.appendChild(g);
};

// 14. Dismantled & Dented Armor: bright orange armor fracture cracks on chest/helmet
QoL_StatusVisuals.prototype.drawArmorDamage = function( _svg, _dir, _dismantled, _dented )
{
	var cx = QoL_StatusVisuals.CENTER;
	var g = this.makeSvgEl('g', {});

	if (_dismantled > 0)
	{
		var bx = cx + _dir * 3;
		var by = 112;
		// Primary fracture zigzag across chest
		this.addOutlinedPath(
			g,
			'M ' + (bx - 9).toFixed(1) + ' ' + (by - 7)
				+ ' L ' + (bx - 2).toFixed(1) + ' ' + (by - 1)
				+ ' L ' + (bx - 5).toFixed(1) + ' ' + (by + 4)
				+ ' L ' + (bx + 4).toFixed(1) + ' ' + (by + 9),
			'#ff941a', 2.1, '#260d02', 1.7
		);
		if (_dismantled >= 2)
		{
			this.addOutlinedPath(
				g,
				'M ' + (bx - 2).toFixed(1) + ' ' + (by - 1)
					+ ' L ' + (bx + 7).toFixed(1) + ' ' + (by - 5)
					+ ' L ' + (bx + 10).toFixed(1) + ' ' + (by + 1),
				'#ffb840', 1.8, '#260d02', 1.5
			);
		}
		if (_dismantled >= 3)
		{
			this.addOutlinedPath(
				g,
				'M ' + (bx - 5).toFixed(1) + ' ' + (by + 4)
					+ ' L ' + (bx - 11).toFixed(1) + ' ' + (by + 8),
				'#ffd369', 1.6, '#260d02', 1.4
			);
		}
	}

	if (_dented)
	{
		var dx = cx + _dir * 5;
		var dy = 97;
		// Crisp indented armor dent impact crease
		this.addOutlinedPath(
			g,
			'M ' + (dx - 6).toFixed(1) + ' ' + (dy - 4)
				+ ' L ' + dx.toFixed(1) + ' ' + (dy + 1)
				+ ' L ' + (dx + 6).toFixed(1) + ' ' + (dy - 3),
			'#ffa726', 2.2, '#291002', 1.7
		);
		g.appendChild(this.makeSvgEl('line', {
			x1: dx.toFixed(1), y1: (dy + 1), x2: (dx + _dir * 2).toFixed(1), y2: (dy + 6),
			stroke: '#ffd670', 'stroke-width': '1.6', 'stroke-linecap': 'round'
		}));
	}

	_svg.appendChild(g);
};

// 15. Frostbound & Grave Chill: pale icy-blue frost crystals around shoulders & baseplate
QoL_StatusVisuals.prototype.drawCold = function( _svg, _coldMask )
{
	var cx = QoL_StatusVisuals.CENTER;
	var g = this.makeSvgEl('g', { 'class': 'qol-sv-shimmer' });
	var fillCol = (_coldMask === 2) ? '#6de8dc' : '#a8eeff';
	var hiCol = (_coldMask === 2) ? '#c9fff9' : '#ebfbff';
	var edgeCol = '#0d3145';

	// Baseplate frost shard clusters (left & right)
	var shards = [
		[cx - 28, 142, cx - 34, 131, cx - 23, 138],
		[cx - 22, 144, cx - 26, 135, cx - 17, 142],
		[cx + 28, 142, cx + 34, 131, cx + 23, 138],
		[cx + 22, 144, cx + 26, 135, cx + 17, 142]
	];
	for (var i = 0; i < shards.length; ++i)
	{
		var s = shards[i];
		g.appendChild(this.makeSvgEl('polygon', {
			points: s[0] + ',' + s[1] + ' ' + s[2] + ',' + s[3] + ' ' + s[4] + ',' + s[5],
			fill: fillCol,
			stroke: edgeCol,
			'stroke-width': '1.1',
			'stroke-linejoin': 'round'
		}));
	}

	// Small snowflake star crystals near shoulders
	var stars = [
		{ x: cx - 26, y: 97, r: 4.5 },
		{ x: cx + 26, y: 95, r: 4.0 }
	];
	for (var j = 0; j < stars.length; ++j)
	{
		var st = stars[j];
		var r = st.r;
		var d = 'M ' + st.x + ' ' + (st.y - r) + ' L ' + st.x + ' ' + (st.y + r)
			+ ' M ' + (st.x - r * 0.86).toFixed(1) + ' ' + (st.y - r * 0.5).toFixed(1)
			+ ' L ' + (st.x + r * 0.86).toFixed(1) + ' ' + (st.y + r * 0.5).toFixed(1)
			+ ' M ' + (st.x - r * 0.86).toFixed(1) + ' ' + (st.y + r * 0.5).toFixed(1)
			+ ' L ' + (st.x + r * 0.86).toFixed(1) + ' ' + (st.y - r * 0.5).toFixed(1);
		this.addOutlinedPath(g, d, hiCol, 1.45, edgeCol, 1.3);
	}
	_svg.appendChild(g);
};

// 16a. Rattled: trembling jitter zig-zags beside both temples
QoL_StatusVisuals.prototype.drawRattled = function( _svg )
{
	var cx = QoL_StatusVisuals.CENTER;
	var g = this.makeSvgEl('g', { 'class': 'qol-sv-jitter' });
	var dL = 'M ' + (cx - 17) + ' 67 L ' + (cx - 21) + ' 71 L ' + (cx - 17) + ' 75 L ' + (cx - 21) + ' 79';
	var dR = 'M ' + (cx + 17) + ' 67 L ' + (cx + 21) + ' 71 L ' + (cx + 17) + ' 75 L ' + (cx + 21) + ' 79';
	this.addOutlinedPath(g, dL, '#f0d890', 1.7, '#291e09', 1.4);
	this.addOutlinedPath(g, dR, '#f0d890', 1.7, '#291e09', 1.4);
	_svg.appendChild(g);
};

// 16b. Worn Down / Deep Impact: heavy downward slate weight/sweat arcs off shoulders
QoL_StatusVisuals.prototype.drawFatigueWeight = function( _svg, _wornDown, _deepImpact )
{
	var cx = QoL_StatusVisuals.CENTER;
	var col = _deepImpact ? '#5b88bf' : '#8eb3d6';
	var g = this.makeSvgEl('g', { 'class': 'qol-sv-heavy' });
	var sides = [-1, 1];
	for (var i = 0; i < 2; ++i)
	{
		var s = sides[i];
		var x1 = cx + s * 20;
		var x2 = cx + s * 26;
		var d = 'M ' + x1 + ' 92 Q ' + (cx + s * 27) + ' 99 ' + x2 + ' 111';
		this.addOutlinedPath(g, d, col, _deepImpact ? 2.4 : 1.9, '#0e1926', 1.6);
		// Downward arrowhead showing heavy drag
		g.appendChild(this.makeSvgEl('polygon', {
			points: x2 + ',115 ' + (x2 - 3.2) + ',109.5 ' + (x2 + 3.2) + ',109.5',
			fill: col,
			stroke: '#0e1926',
			'stroke-width': '0.9'
		}));
	}
	_svg.appendChild(g);
};

// 17. Bone Plating: small intact pale-ivory bone-shield pip on chest
QoL_StatusVisuals.prototype.drawBonePlating = function( _svg, _dir )
{
	var x = QoL_StatusVisuals.CENTER + _dir * 10;
	var y = 117;
	var g = this.makeSvgEl('g', {});
	var d = 'M ' + (x - 5.2).toFixed(1) + ' ' + (y - 5.5)
		+ ' L ' + (x + 5.2).toFixed(1) + ' ' + (y - 5.5)
		+ ' L ' + (x + 4.8).toFixed(1) + ' ' + (y + 1.0)
		+ ' Q ' + x.toFixed(1) + ' ' + (y + 6.5) + ' ' + x.toFixed(1) + ' ' + (y + 6.8)
		+ ' Q ' + x.toFixed(1) + ' ' + (y + 6.5) + ' ' + (x - 4.8).toFixed(1) + ' ' + (y + 1.0) + ' Z';
	g.appendChild(this.makeSvgEl('path', {
		d: d,
		fill: '#f4edd8',
		stroke: '#332818',
		'stroke-width': '1.4',
		'stroke-linejoin': 'round'
	}));
	// Rib seam lines across bone plate
	g.appendChild(this.makeSvgEl('line', { x1: (x - 3.2).toFixed(1), y1: (y - 2.0), x2: (x + 3.2).toFixed(1), y2: (y - 2.0), stroke: '#8c7a5b', 'stroke-width': '1.0', 'stroke-linecap': 'round' }));
	g.appendChild(this.makeSvgEl('line', { x1: (x - 2.6).toFixed(1), y1: (y + 1.0), x2: (x + 2.6).toFixed(1), y2: (y + 1.0), stroke: '#8c7a5b', 'stroke-width': '1.0', 'stroke-linecap': 'round' }));
	_svg.appendChild(g);
};

// 18. Taking Aim: crisp golden crosshair reticle near ranged weapon
QoL_StatusVisuals.prototype.drawTakingAim = function( _svg, _dir )
{
	var x = QoL_StatusVisuals.CENTER + _dir * 31;
	var y = 82;
	var g = this.makeSvgEl('g', { 'class': 'qol-sv-aim' });
	var inner = this.makeSvgEl('g', {
		transform: 'translate(' + x.toFixed(1) + ',' + y + ')'
	});
	inner.appendChild(this.makeSvgEl('circle', {
		cx: '0', cy: '0', r: '7.2',
		fill: 'none', stroke: '#291c03', 'stroke-width': '3.0'
	}));
	inner.appendChild(this.makeSvgEl('circle', {
		cx: '0', cy: '0', r: '7.2',
		fill: 'none', stroke: '#ffd84d', 'stroke-width': '1.6'
	}));
	var ticks = 'M 0 -10.5 L 0 -4.8 M 0 4.8 L 0 10.5 M -10.5 0 L -4.8 0 M 4.8 0 L 10.5 0';
	this.addOutlinedPath(inner, ticks, '#ffe678', 1.5, '#291c03', 1.3);
	inner.appendChild(this.makeSvgEl('circle', { cx: '0', cy: '0', r: '1.5', fill: '#ff5238' }));
	g.appendChild(inner);
	_svg.appendChild(g);
};

// 19. Disrupted Flow: 1..6 stacking jagged amber broken-wave pips along baseplate front
QoL_StatusVisuals.prototype.drawDisruptedFlow = function( _svg, _stacks )
{
	var cx = QoL_StatusVisuals.CENTER;
	var g = this.makeSvgEl('g', {});
	var n = Math.max(1, Math.min(6, _stacks));
	var spacing = 9.0;
	var startX = cx - ((n - 1) * spacing) * 0.5;
	for (var i = 0; i < n; ++i)
	{
		var px = startX + i * spacing;
		var py = 152.0 - Math.abs(px - cx) * 0.10;
		var d = 'M ' + (px - 3.2).toFixed(1) + ' ' + (py + 2.2).toFixed(1)
			+ ' L ' + (px - 1.0).toFixed(1) + ' ' + (py - 2.4).toFixed(1)
			+ ' L ' + (px + 1.0).toFixed(1) + ' ' + (py + 2.2).toFixed(1)
			+ ' L ' + (px + 3.2).toFixed(1) + ' ' + (py - 2.4).toFixed(1);
		this.addOutlinedPath(g, d, '#ffb638', 1.9, '#2b1603', 1.5);
	}
	_svg.appendChild(g);
};

// 20a. Warded: pale-blue protective runic baseplate ring
QoL_StatusVisuals.prototype.drawWarded = function( _svg )
{
	var cx = QoL_StatusVisuals.CENTER;
	var g = this.makeSvgEl('g', { 'class': 'qol-sv-pulse-slow' });
	g.appendChild(this.makeSvgEl('ellipse', {
		cx: cx, cy: '140', rx: '33.0', ry: '12.0',
		fill: 'none', stroke: '#0c273b', 'stroke-width': '4.2', 'stroke-opacity': '0.80'
	}));
	g.appendChild(this.makeSvgEl('ellipse', {
		cx: cx, cy: '140', rx: '33.0', ry: '12.0',
		fill: 'none', stroke: '#7cd8ff', 'stroke-width': '2.1'
	}));
	g.appendChild(this.makeSvgEl('ellipse', {
		cx: cx, cy: '140', rx: '37.5', ry: '14.2',
		fill: 'none', stroke: '#bfeaff', 'stroke-width': '1.2',
		'stroke-dasharray': '4.5 5.5', 'stroke-opacity': '0.85'
	}));
	_svg.appendChild(g);
};

// 20b. Cursed: rising dark-violet hex wisps
QoL_StatusVisuals.prototype.drawCursed = function( _svg, _dir )
{
	var cx = QoL_StatusVisuals.CENTER;
	var wisps = [
		{ x: -18, y: 112, cls: 'qol-sv-rise-1' },
		{ x: 18, y: 108, cls: 'qol-sv-rise-2' },
		{ x: 2, y: 100, cls: 'qol-sv-rise-3' }
	];
	for (var i = 0; i < wisps.length; ++i)
	{
		var w = wisps[i];
		var g = this.makeSvgEl('g', { 'class': w.cls });
		var bx = cx + _dir * w.x;
		var by = w.y;
		var d = 'M ' + bx.toFixed(1) + ' ' + by
			+ ' C ' + (bx + 5).toFixed(1) + ' ' + (by - 7)
			+ ' ' + (bx - 5).toFixed(1) + ' ' + (by - 15)
			+ ' ' + (bx + 1).toFixed(1) + ' ' + (by - 23);
		this.addOutlinedPath(g, d, '#b552ff', 2.3, '#220636', 1.8);
		// Small violet hex diamond at crest
		g.appendChild(this.makeSvgEl('polygon', {
			points: (bx + 1).toFixed(1) + ',' + (by - 27)
				+ ' ' + (bx + 3.5).toFixed(1) + ',' + (by - 24)
				+ ' ' + (bx + 1).toFixed(1) + ',' + (by - 21)
				+ ' ' + (bx - 1.5).toFixed(1) + ',' + (by - 24),
			fill: '#e3b3ff',
			stroke: '#220636',
			'stroke-width': '0.9'
		}));
		_svg.appendChild(g);
	}
};

QoL_StatusVisuals.prototype.buildContentSig = function( _d )
{
	return (_d.facingRight ? 'R' : 'L')
		+ '|' + Math.round((_d.opacity || 0.9) * 100)
		+ '|' + (_d.staggered ? '1' : '0')
		+ '|' + (_d.overwhelmed || 0)
		+ '|' + (_d.goblinPoison ? '1' : '0')
		+ '|' + (_d.spiderPoison ? '1' : '0')
		+ '|' + (_d.bleeding || 0)
		+ '|' + (_d.shellshocked ? '1' : '0')
		+ '|' + (_d.debilitated ? '1' : '0')
		+ '|' + (_d.taunted ? '1' : '0')
		+ '|' + (_d.taunting ? '1' : '0')
		+ '|' + (_d.riposte || 0)
		+ '|' + (_d.indomitable ? '1' : '0')
		+ '|' + (_d.adrenaline ? '1' : '0')
		+ '|' + (_d.killingFrenzy ? '1' : '0')
		+ '|' + (_d.dodge ? '1' : '0')
		+ '|' + (_d.hookedShield ? '1' : '0')
		+ '|' + (_d.dismantled || 0)
		+ '|' + (_d.dentedArmor ? '1' : '0')
		+ '|' + (_d.cold || 0)
		+ '|' + (_d.rattled ? '1' : '0')
		+ '|' + (_d.wornDown ? '1' : '0')
		+ '|' + (_d.deepImpact ? '1' : '0')
		+ '|' + (_d.bonePlating ? '1' : '0')
		+ '|' + (_d.takingAim ? '1' : '0')
		+ '|' + (_d.disruptedFlow || 0)
		+ '|' + (_d.warded ? '1' : '0')
		+ '|' + (_d.cursed ? '1' : '0');
};

QoL_StatusVisuals.prototype.renderEntry = function( _entry )
{
	var d = _entry.data;
	if (d === null || d === undefined)
		return;

	var sig = this.buildContentSig(d);
	if (_entry.lastSig === sig)
		return;
	_entry.lastSig = sig;

	_entry.rootEl.innerHTML = '';

	var sz = QoL_StatusVisuals.CANVAS_SIZE;
	var svg = this.makeSvgEl('svg', {
		width: '' + sz,
		height: '' + sz,
		viewBox: '0 0 ' + sz + ' ' + sz,
		'class': 'qol-sv-svg',
		style: 'overflow:visible; pointer-events:none; opacity:' + (_entry.opacity).toFixed(2) + ';'
	});

	var dir = _entry.facingRight ? 1 : -1;

	// Layer 1: Baseplate rings & grounding effects (drawn first so torso effects sit cleanly above)
	if (d.warded)
		this.drawWarded(svg);
	if (d.taunting)
		this.drawTaunting(svg);
	if (d.cold > 0)
		this.drawCold(svg, d.cold);
	if (d.indomitable)
		this.drawIndomitable(svg);
	if (d.disruptedFlow > 0)
		this.drawDisruptedFlow(svg, d.disruptedFlow);

	// Layer 2: Back-shoulder & ambient motion trails
	if (d.dodge)
		this.drawDodge(svg, dir);
	if (d.staggered)
		this.drawStaggered(svg, dir);
	if (d.adrenaline)
		this.drawAdrenaline(svg);
	if (d.killingFrenzy)
		this.drawKillingFrenzy(svg, dir);

	// Layer 3: Torso & armor status visuals
	if (d.dismantled > 0 || d.dentedArmor)
		this.drawArmorDamage(svg, dir, d.dismantled || 0, d.dentedArmor === true);
	if (d.bonePlating)
		this.drawBonePlating(svg, dir);
	if (d.wornDown || d.deepImpact)
		this.drawFatigueWeight(svg, d.wornDown === true, d.deepImpact === true);
	if (d.overwhelmed > 0)
		this.drawOverwhelmed(svg, dir, d.overwhelmed);

	// Layer 4: DoTs & rising/dripping effects
	if (d.goblinPoison)
		this.drawGoblinPoison(svg, dir);
	if (d.spiderPoison)
		this.drawSpiderPoison(svg, dir);
	if (d.bleeding > 0)
		this.drawBleeding(svg, dir, d.bleeding);
	if (d.cursed)
		this.drawCursed(svg, dir);

	// Layer 5: Head & front weapon/shield crisp callouts
	if (d.shellshocked)
		this.drawShellshocked(svg);
	if (d.rattled)
		this.drawRattled(svg);
	if (d.taunted)
		this.drawTaunted(svg, dir);
	if (d.debilitated)
		this.drawDebilitated(svg, dir);
	if (d.hookedShield)
		this.drawHookedShield(svg, dir);
	if (d.riposte > 0)
		this.drawRiposte(svg, dir, d.riposte);
	if (d.takingAim)
		this.drawTakingAim(svg, dir);

	_entry.rootEl.appendChild(svg);
};

QoL_StatusVisuals.prototype.applyTransform = function( _entry )
{
	var cam = this.mCam;
	// Hide on-character effects when unit is above the camera's current elevation slice
	if (_entry.tileLevel > cam.level)
	{
		if (_entry.lastVisible)
		{
			_entry.lastVisible = false;
			_entry.rootEl.style.display = 'none';
		}
		return;
	}

	if (!_entry.lastVisible)
	{
		_entry.lastVisible = true;
		_entry.rootEl.style.display = 'block';
	}

	var f = 1.0 / (cam.zoom * cam.uiScale);
	var sx = this.mCachedCenterX + (_entry.wx - cam.camX) * f;
	var sy = this.mCachedCenterY + (cam.camY - (_entry.wy + QoL_StatusVisuals.TORSO_OFFSET_Y)) * f;
	var scale = Math.max(0.42, Math.min(2.2, f));
	var tx = sx - QoL_StatusVisuals.CENTER * scale;
	var ty = sy - QoL_StatusVisuals.CENTER * scale;
	var tf = 'translate3d(' + tx.toFixed(1) + 'px,' + ty.toFixed(1) + 'px,0) scale(' + scale.toFixed(4) + ')';

	if (_entry.lastTransform !== tf)
	{
		_entry.lastTransform = tf;
		_entry.rootEl.style.webkitTransform = tf;
		_entry.rootEl.style.transform = tf;
	}
};

QoL_StatusVisuals.prototype.applyAllTransforms = function()
{
	var keys = Object.keys(this.mItems);
	for (var i = 0; i < keys.length; ++i)
	{
		this.applyTransform(this.mItems[keys[i]]);
	}
};

QoL_StatusVisuals.prototype.setEntries = function( _entries )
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
		}

		var entry = this.mItems[data.id];
		if (entry === undefined)
			entry = this.createEntry(data.id);

		entry.wx = (data.wx !== undefined && data.wx !== null) ? data.wx : 0;
		entry.wy = (data.wy !== undefined && data.wy !== null) ? data.wy : 0;
		entry.tileLevel = (data.tileLevel !== undefined && data.tileLevel !== null) ? data.tileLevel : 0;
		entry.facingRight = (data.facingRight === true);
		entry.opacity = (typeof data.opacity === 'number') ? data.opacity : 0.9;
		entry.data = data;

		this.renderEntry(entry);
		this.applyTransform(entry);
	}

	var self = this;
	Object.keys(this.mItems).forEach(function( _id )
	{
		if (!(_id in keep))
			self.removeEntry(_id);
	});
};

QoL_StatusVisuals.prototype.updateCamera = function( _cam )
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
					if (entry.data !== null)
						entry.data.facingRight = nextFacing;
					this.renderEntry(entry);
				}
			}
		}
	}

	this.applyAllTransforms();
};

QoL_StatusVisuals.prototype.clear = function()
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
