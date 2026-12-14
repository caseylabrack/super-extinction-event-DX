-- Cart: main.p8 (Intro sequence + Spherical-distorted vector menu)
local M = require("p8_math")
local G = require("p8_gfx")
local Audio = require("p8_audio")
local Input = require("p8_input")
local Save = require("p8_save")
local Sh = require("shared")

local Cart = {}

local abs, flr, mid, sgn = M.abs, M.flr, M.mid, M.sgn
local cos, sin, atan2 = M.cos, M.sin, M.atan2
local rnd, srand, add, del, all, split = M.rnd, M.srand, M.add, M.del, M.all, M.split

local cls, camera, color, line, circ, circfill, pset, pal =
    G.cls, G.camera, G.color, G.line, G.circ, G.circfill, G.pset, G.pal
local sfx, music, astat = Audio.sfx, Audio.music, Audio.stat
local btn, btnp = Input.btn, Input.btnp
local cartdata, dget, dset = Save.cartdata, Save.dget, Save.dset

local LEFT, RIGHT, UP, DOWN, BTN_O, BTN_X = 0, 1, 2, 3, 4, 5

local vstring, cvstring = Sh.vstring, Sh.cvstring
local disto, rndr, tconcat, contains, cprint = Sh.disto, Sh.rndr, Sh.tconcat, Sh.contains, Sh.cprint
local translate, scale, gpos, addchild, renderpoly, pushtransforms, render_ent =
    Sh.translate, Sh.scale, Sh.gpos, Sh.addchild, Sh.renderpoly, Sh.pushtransforms, Sh.render_ent
local easeoutcubic = Sh.easeoutcubic
local rexgoals, diamgoals = Sh.rexgoals, Sh.diamgoals

-- local EXT_PAL = split("129,130,14,132,133,134,135,136,137,138,139,140,141,142,143,0")
local EXT_PAL = split("7,130,14,132,133,134,135,136,137,138,139,140,141,142,143,0")

-- Raw vector artwork tables
local RAW_BRONTO_IDLE = split("-4.32,-4.1,-8.39,-3.08,-2.28,-10.2,1.79,-10.2,3.82,-20.38,7.89,-20.38,7.89,-17.32,5.86,-17.32,4.84,-9.18,4.33,-1.04,2.81,-1.3,1.79,-4.1,-1.26,-4.1,-1.77,-1.04,-3.3,-0.79")
local RAW_BRONTO_RUN1 = split("-4.34,-3.73,-8.62,-3.73,-2.2,-10.15,2.08,-10.15,6.36,-16.57,10.64,-16.57,10.64,-13.36,8.5,-13.36,5.29,-9.08,7.97,-1.59,6.36,-0.79,2.08,-3.73,-1.13,-3.73,-3.8,-0.52,-5.41,-0.25")
local RAW_BRONTO_RUN2 = split("-4.38,-3.69,-8.7,-3.69,-2.22,-10.18,2.1,-10.18,6.43,-16.66,10.75,-16.66,10.75,-13.42,8.59,-13.42,5.35,-9.1,3.72,-0.45,1.02,-0.72,2.1,-3.69,-1.14,-3.69,-0.6,-0.45,-3.3,-0.18")
local RAW_TREEPTS     = split("3.62,-8.69,3.04,-10.49,12.04,-11.49,10.04,-15.49,3.04,-16.49,2.04,-14.49,0.56,-18.11,-1.87,-19.29,-9.1,-16.13,-9.48,-13.86,-7.96,-11.49,-5.96,-13.49,0.04,-11.49,-1.66,-9.52,-2.83,-5.74,-3.07,0.17,-0.96,5.51,4.04,4.4,2.78,-0.14,2.92,-5.38,3.62,-8.69")
local RAW_PTEROPTS1   = split("-9.49,2.5,-1.18,-2.28,-0.49,-8.5,3.91,-0.48,5.51,-1.5,4.51,-4.5,7.51,-3.5,9.51,-1.5,12.51,0.5,7.51,0.5,5.9,1.66,3.51,1.5,0.41,3.03,-1.62,0.75,-2.49,1.5,-4.53,1.14,-9.49,2.5")
local RAW_PTEROPTS2   = split("-10.49,1.5,-2.18,-3.28,2.91,-1.48,4.51,-2.5,3.51,-5.5,6.51,-4.5,8.51,-2.5,11.51,-0.5,6.51,-0.5,4.9,0.66,2.51,0.5,6.51,3.5,4.51,3.5,1.02,8.36,-1.44,3.97,-0.59,2.03,-2.62,-0.25,-3.49,0.5,-5.53,0.14,-10.49,1.5")
local RAW_EARTH2F     = split("-4.8,-21.8,-4.8,-21.5,-4.6,-21.8,-4.3,-21.7,-4.4,-21.5,-4.2,-21.3,-4,-21.5,-3.9,-21.8,-3.9,-22,-3.5,-22.1,-3.2,-22,-3.1,-21.9,-3.2,-21.7,-3.1,-21.6,-3,-21.5,-3.4,-21.2,-3.6,-21.1,-3.8,-21.2,-3.9,-21,-4.1,-20.6,-4.3,-20.4,-4.6,-20.3,-4.7,-20.2,-4.7,-20,-5,-19.9,-5.3,-19.6,-5.5,-19.2,-5.6,-19,-5.6,-18.6,-5.3,-18.6,-5,-18.1,-4.7,-18.2,-4.2,-18.1,-3.7,-17.9,-3.3,-17.9,-3,-17.8,-2.2,-17.9,-2.2,-17.6,-2,-17.3,-1.7,-16.9,-1.2,-16.7,-1,-16.8,-0.9,-17.2,-1.3,-17.7,-1.5,-17.9,-1.1,-18.1,-0.9,-18.4,-0.8,-18.7,-0.9,-18.9,-1.2,-19.1,-1.6,-19.3,-1.4,-19.6,-1.6,-19.9,-1.9,-20.3,-1.8,-20.4,-1.1,-20.4,-1,-20.6,-0.4,-20.4,-0.2,-20.3,0.2,-20.4,0.3,-20.1,0.6,-19.8,0.9,-19.8,1.1,-19.7,1.4,-19.9,1.4,-20.3,1.4,-20.4,1.8,-20.2,2.9,-19.7,2.9,-19.5,3.4,-19.4,3.7,-19.3,4.2,-19.3,4.4,-19.2,4.7,-19,4.9,-19,5.1,-18.9,5.4,-18.6,5.3,-18.3,4.9,-18,4.8,-17.7,4.3,-17.5,3.7,-17.4,3,-17.2,2.9,-16.9,2.6,-16.6,2.1,-15.7,2.4,-15.8,2.7,-16.4,3.1,-16.8,3.6,-17,3.9,-16.8,3.8,-16.5,4.3,-15.9,4.8,-15.9,5.3,-16,5.3,-16.5,5.5,-16.3,5.8,-16.2,5.6,-15.8,5,-15.5,4.8,-15.2,4.6,-14.9,4.3,-14.8,4.1,-15.1,4.5,-15.6,3.7,-15.3,3.8,-15.2,3.5,-15,3,-14.5,2.9,-14.2,3.1,-13.8,3.3,-13.8,2.4,-13.4,2.1,-13.2,2.6,-13.4,2.8,-13.3,2.1,-13,2.1,-12.7,2,-12.3,1.7,-12.5,2,-12.1,1.8,-11.5,1.8,-11.8,1.6,-11.9,1.4,-12.3,1.4,-12.1,1.7,-11.4,1.9,-11.4,2.1,-10.8,2,-10.4,1.6,-10.2,1.4,-9.9,1.2,-9.8,1,-9.5,0.7,-9.1,0.4,-8.6,0.4,-8.2,0.7,-7.6,1.4,-6.6,1.4,-6.1,1.4,-5.8,1.1,-5.7,0.8,-6,0.1,-6.8,0.1,-7.1,-0.5,-7.7,-0.7,-7.7,-1,-7.4,-1.6,-7.7,-2.1,-7.6,-2.5,-7.5,-3,-7.4,-2.8,-6.9,-3.4,-6.8,-3.8,-7,-4.1,-6.9,-4.5,-6.9,-5.1,-6.7,-5.4,-6.3,-5.8,-6,-6.1,-5.6,-6,-5,-5.9,-4.9,-6.1,-4.1,-6.1,-3.2,-5.7,-2.4,-5.4,-2.1,-5,-1.6,-4.5,-1.5,-4.3,-1.4,-3,-1.9,-2.7,-2.2,-2.6,-3,-1.9,-3.4,-1.2,-3.5,-1.1,-3.2,-1.3,-2.9,-1.2,-2.5,-1.3,-1.9,-1.4,-2,-1.4,-1,-1.6,-0.7,-0.5,-0.8,-0.3,-1,0.5,-1,1.1,-0.7,1.2,-0.4,1.1,0.2,1.2,0.5,1.1,1.1,1.4,1.5,2.1,2,2.5,2.1,3.2,1.7,3.3,1.5,4.1,1.6,4.5,1.8,4.7,1.7,5,1.3,5.2,1.2,5.2,0.7,5.7,0.2,6,0.2,6.5,-0.3,6.7,-0.6,7,-0.5,6.9,-0.2,6.7,-0.1,6.9,0.4,6.8,0.7,7.1,1,7.3,0.9,7.3,0.6,7.1,0.4,7,0.1,7.5,-0.2,7.4,-0.5,7.5,-0.6,7.8,-0.3,8.1,-0.4,8.5,-0.1,9.4,-0.3,9.7,-0.2,10,-0.2,10.2,-0.5,11.2,-0.8,10.9,-0.6,11.1,-0.4,11.5,-0.4,11.8,-0.3,12,0.1,12.2,0,12.7,0.2,13.3,0.6,13.8,0.9,14.3,0.9,14.6,0.6,15.6,0.7,16.3,1.1,16.9,2.1,17.1,2.1,17.2,2.4,16.9,2.9,17.1,3,17.8,2.9,17.9,3.3,18.1,2.9,19.2,3,19.4,3.3,19.4,3.6,19.8,3.3,20.5,3.3,21,3.1,21.5,3.3,22,3.7,22.2,3.7,22.5,3.6,22.6,3.8,22.8,4.6,22.8,5.4,22.6,5.8,22.2,6.6,22.1,7.2,21.7,8.1,21.7,9,21.5,10,21.4,10.2,21.3,10.9,20.9,11.6,20.8,12,20.6,12.3,20.4,12.6,20.1,12.7,19.6,13.1,19.3,13.3,18.9,13.6,18.5,14.1,18.2,14.6,18.1,14.9,18.1,15.1,17.9,15.8,17.6,16.1,17.1,16.9,16.5,17.6,16.2,18,15.8,18.5,15.4,18.9,14.9,18.9,14.7,18.9,14.4,19,14.2,18.8,14.2,19,14.6,19.2,14.5,19.5,14.6,19.6,14.6,19.8,14.2,20.3,13.6,20.6,12.9,20.9,12.6,20.9,12.6,21.1,12.5,21.4,12.5,21.5,12.3,21.7,11.9,21.8,11.6,21.8,11.5,21.9,11.5,22.2,11.7,22.3,11.9,22.1,12,22.3,11.6,22.4,11.3,22.7,11.1,23.2,10.8,23.3,10.5,23.5,10.4,23.7,10.6,23.9,10.9,23.9,10.7,24.2,10.4,24.4,10.1,24.8,9.8,24.9,9.6,25.1,9.7,25.3,9.8,25.4,9.4,25.5,9,25.7,8.9,26,8.5,26,8.2,25.9,7.9,25.8,7.8,25.7,7.9,25.5,7.8,25.4,7.8,25,7.9,24.7,8.3,24.4,7.8,24.4,8.1,24.1,8.3,23.6,8.6,23.6,8.9,23,8.6,22.9,8.5,23.3,8.3,23.3,8.6,22.3,8.7,22,8.6,21.7,8.6,21.3,8.8,21.3,9.3,20,9.4,19.4,9.4,18.9,9.5,18.6,9.4,18.1,9.6,17.6,9.7,16.8,9.9,14.9,9.8,14.2,9.7,13.7,9.2,13.5,9.1,13.3,8.2,13.1,7.3,12.8,6.9,12.6,6.7,12.3,6.8,12.1,6.3,11.6,5.7,10.9,5.1,10,4.7,9.6,3.9,9.2,4,9,3.7,8.6,3.8,8.2,4.1,7.8,4.3,7.4,4.2,7.2,4,7.5,3.7,7.4,3.8,7.2,3.6,6.8,3.8,6.7,4,6,3.9,5.8,4.4,5.4,4.5,4.8,4.8,4.7,5,4.1,4.8,4,4.9,3.7,4.7,3.3,4.8,3.1,4.6,2.7,4.2,2.4,4.1,2,3.6,1.8,3,2.4,3.3,2.6,2.9,2.8,2.8,2.5,2.6,2.6,2.5,2.5,1.8,2.5,1.5,2.4,1.5,2.2,0.8,1.9,0.7,2.1,0.3,1.8,0.3,1.4,-0.8,0.7,-0.9,0.4,-1.2,0.6,-1.9,0.5,-2.3,0.4,-2.6,0.4,-3.1,0.2,-3.7,-0.2,-4.3,-0.4,-5.1,0,-5.8,-0.1,-6.3,-0.3,-7.2,-0.5,-7.7,-0.8,-8.4,-0.9,-8.6,-1.1,-9.1,-1.3,-9.5,-1.8,-9.3,-2.3,-9.6,-2.9,-10,-3.3,-10.5,-3.7,-10.7,-3.9,-11.1,-4.2,-11,-4.5,-11.5,-4.8,-11.6,-5.1,-11.8,-5.1,-12.2,-5.6,-12.5,-6.4,-12.4,-6.6,-13,-6.8,-13.1,-6.6,-13,-6.1,-12.4,-5.3,-12.4,-5,-12,-4.5,-11.8,-4.1,-11.6,-3.7,-11.6,-3.4,-11.4,-3.4,-11.1,-3,-11.3,-2.7,-11.4,-3,-11.7,-3.3,-12.2,-3.6,-12.2,-4.2,-12.7,-4.5,-13.1,-4.7,-13.3,-4.9,-13.1,-4.9,-12.9,-5.3,-13.2,-5.7,-13.4,-5.8,-13.7,-6.7,-13.9,-7.3,-14.2,-7.8,-14.5,-7.9,-14.8,-7.9,-14.9,-8.2,-15.1,-8.7,-15.3,-9.3,-15.5,-9.9,-15.4,-10.3,-15.5,-10.5,-15.3,-10.9,-15.2,-11.2,-15.2,-11.6,-15,-12,-14.7,-12.7,-14.5,-13.3,-14.5,-13.8,-14.4,-13.9,-14.1,-13.8,-14.1,-13.4,-14,-13.5,-13.9,-13.9,-13.9,-14.2,-14.3,-14.7,-14.7,-14.9,-14.7,-15.2,-14.5,-15.5,-14.7,-15.6,-14.6,-15.9,-14.7,-16.2,-14.6,-16.4,-14.7,-16.6,-14.6,-17,-14.6,-17.3,-14.5,-17.6,-14.9,-17.6,-15,-17.7,-15,-18.1,-15.3,-18.3,-15.5,-18.3,-15.6,-18.5,-15.6,-18.7,-15.8,-18.6,-16,-18.4,-16.3,-18.3,-16.7,-18.2,-16.5,-18.4,-16.1,-18.7,-15.9,-18.8,-15.9,-18.8,-16.2,-18.7,-16.5,-18.5,-16.9,-18.3,-17,-18.1,-17.3,-17.9,-17.7,-17.7,-17.9,-17.5,-18.2,-17.4,-18.4,-17.2,-18.7,-17.1,-18.7,-17.2,-19.2,-16.9,-19.4,-16.9,-19.4,-16.9,-19,-17.1,-18.7,-17.3,-18.6,-17.3,-18.4,-17.4,-17.8,-17.8,-17.6,-18,-17.3,-18.2,-17.5,-18.1,-17.5,-18.2,-17.6,-18.1,-17.5,-18.3,-17.7,-18.2,-17.5,-18.3,-17.7,-18.2,-17.8,-18.3,-17.4,-18.6,-17.3,-18.7,-17.5,-18.7,-17.3,-19,-17.1,-19.2,-17,-19.3,-16.7,-19.5,-16.5,-19.6,-16.3,-19.8,-16.2,-19.7,-16,-19.8,-16,-19.8,-15.8,-19.9,-15.7,-20,-15.6,-20.1,-15.4,-20.2,-15.6,-20.1,-15.7,-20.1,-15.7,-20.2,-15.8,-20.2,-15.8,-20.3,-15.6,-20.4,-15.4,-20.6,-15.2,-20.7,-14.9,-20.8,-14.9,-20.8,-15.1,-20.6,-15,-20.6,-14.8,-20.8,-14.7,-20.9,-14.4,-21.2,-14.3,-21.3,-14.1,-21.5,-14,-21.4,-13.8,-21.5,-13.5,-21.6,-13.3,-21.7,-13.2,-21.7,-12.9,-21.8,-12.9,-21.8,-12.6,-21.9,-12.6,-21.8,-12.8,-21.7,-12.6,-21.7,-12.6,-21.7,-12.7,-21.6,-12.6,-21.6,-12.5,-21.6,-12.4,-21.5,-12.3,-21.4,-12.1,-21.4,-12.1,-21.3,-11.9,-21.2,-11.9,-21.1,-11.8,-21,-11.6,-21.2,-11.3,-21.2,-11.2,-21.2,-10.9,-21.3,-10.6,-21.4,-10.6,-21.3,-10.5,-21.3,-10.3,-21.5,-10.3,-21.4,-10.3,-21.2,-9.9,-21.4,-10.1,-21.2,-9.9,-21.2,-9.8,-21.3,-9.6,-21.3,-9.5,-21.2,-9.1,-21.1,-8.9,-21.1,-8.8,-21,-9.1,-20.9,-8.8,-20.8,-8.4,-20.9,-8.2,-21,-8.1,-20.8,-7.8,-21,-8,-21.1,-7.8,-21.2,-7.5,-21.2,-7.2,-21.1,-7,-21.1,-6.7,-21,-6.5,-21.1,-6.2,-21.1,-6.2,-21.3,-6,-21.4,-5.8,-21.3,-5.8,-21.1,-5.7,-21.3,-5.5,-21.3,-5.4,-21.6,-5.6,-21.7,-5.8,-21.8,-5.7,-22.1,-5.5,-22.3,-5.3,-22.3,-5.2,-22.2,-4.9,-21.9,-5.1,-21.8")
local RAW_OVI_IDLE    = split("6.51,-10.95,7.8,-10.5,8.36,-13.14,5.16,-12.97,3.82,-9.27,-5.49,-13.08,-12.33,-12.07,-5.88,-11.51,-3.42,-7.7,-5.83,-6.18,-8.01,-1.19,-5.27,-0.46,-4.99,-1.7,-6.22,-2.2,-4.65,-4.61,-0.39,-6.07,-1.34,-4,1.35,-0.3,3.03,-0.63,0.4,-4.16,3.93,-6.8,5.11,-4.33,4.77,-2.37,6.28,-3.44,8.41,-3.1,7.69,-5.4,5.61,-6.69")
local RAW_OVI_RUN1    = split("7.197,-8.871,9.272,-8.703,9.833,-11.338,6.636,-11.17,3.103,-9.432,-13.047,-12.235,-4.131,-7.861,-5.981,-5.618,-8.729,-1.356,-7.103,-0.571,-4.972,-3.712,-0.598,-5.001,0.636,-3.319,4.617,-1.469,6.3,-1.805,2.542,-4.609,3.944,-6.067,7.085,-5.618,8.206,-6.628,5.627,-7.525")
local RAW_OVI_RUN2    = split("7.309,-8.888,9.384,-8.72,9.945,-11.355,6.748,-11.187,3.215,-9.449,-12.935,-12.253,-4.019,-7.879,-1.818,-4.71,-2.617,-3.112,-2.449,-1.57,-1.159,-1.43,-0.177,-3.589,1.617,-1.766,2.598,-1.85,1.421,-4.991,4.141,-6.533,7.197,-5.635,8.318,-6.645,5.739,-7.542")
local RAW_EGGPTS      = split("1.51,2.5,2.51,1.5,2.51,-1.5,0.51,-3.5,-1.49,-1.5,-1.49,1.5,-0.49,2.5,1.51,2.5")
local RAW_SPINO_IDLE         = split("10.26,-12.41,1.23,-12.29,-1.24,-11.86,-1.69,-6.53,-5.01,-10.97,-7.97,-11,-8.3,-8.11,-10.77,-7.95,-8.95,-3.92,-13.93,1.9,-8.41,-1.98,-6.07,-0.01,-5.59,-3,-2.01,-3.29,1.16,-0.31,1.51,-3.63,0.94,-6.67,1.17,-9.41,11.41,-11.1")
local RAW_SPINO_CATCH        = split("-0.531,-19.007,-2.241,-10.545,-1.676,-6.532,-4.993,-10.968,-7.962,-11.001,-8.287,-8.114,-10.754,-7.949,-9.153,-3.923,-13.918,1.899,-8.397,-1.984,-6.059,-0.01,-5.576,-3.005,-1.994,-3.29,1.169,-0.311,1.519,-3.628,0.95,-6.674,2.422,-9.406,3.767,-18.827,0.344,-11.447")
local RAW_SPINO_WALKIN_DOWN  = split("10.259,-12.415,1.229,-12.293,-1.238,-11.862,-1.689,-6.532,-5.006,-10.968,-7.975,-11.001,-8.3,-8.114,-10.767,-7.949,-8.947,-3.923,-13.931,1.899,-8.41,-1.984,-4.218,-0.242,-5.589,-3.005,-2.006,-3.29,-2.009,-0.465,1.507,-3.628,0.937,-6.674,1.174,-9.406,11.411,-11.102")
local RAW_SPINO_WALKIN_UP    = split("-0.53,-19.01,-2.24,-10.54,-1.68,-6.53,-4.99,-10.97,-7.96,-11,-8.29,-8.11,-10.75,-7.95,-9.15,-3.92,-13.92,1.9,-8.4,-1.98,-4.21,-0.24,-5.58,-3.01,-1.99,-3.29,-2,-0.47,1.52,-3.63,0.95,-6.67,2.42,-9.41,3.77,-18.83,0.34,-11.45")
local RAW_SPINO_WALKOUT_DOWN = split("10.26,-12.42,1.23,-12.29,-1.24,-11.86,-1.69,-6.53,-5.01,-10.97,-7.97,-11,-8.3,-8.11,-10.77,-7.95,-8.95,-3.92,-13.93,1.9,-8.41,-1.98,-7.77,0.3,-5.59,-3.01,-2.01,-3.29,3.09,-0.39,1.51,-3.63,0.94,-6.67,1.17,-9.41,11.41,-11.1")
local RAW_SPINO_WALKOUT_UP   = split("-0.53,-19.01,-2.24,-10.54,-1.68,-6.53,-4.99,-10.97,-7.96,-11,-8.29,-8.11,-10.75,-7.95,-9.15,-3.92,-13.92,1.9,-8.4,-1.98,-7.76,0.3,-5.58,-3.01,-1.99,-3.29,3.1,-0.39,1.52,-3.63,0.95,-6.67,2.42,-9.41,3.77,-18.83,0.34,-11.45")
local RAW_FISH_IDLE          = split("2.97,0.36,0.31,-1.97,-2.49,-0.15,-4.46,-1.42,-3.64,2.15,-2.31,0.94,0.08,2.29")
local RAW_MAMS_IDLE          = split("-1.2,-0.7,-1.5,-2.5,-0.7,-5.3,-1.1,-7.1,2.6,-7.9,1.3,-5,2.6,-3.1,1.1,-3,1.8,-0.7,-0.4,0.2,-3,0.7")
local RAW_MAMS_RUN1          = split("-3.3,-3.4,-1.8,-4.4,1.1,-4.7,2.6,-5.8,4.8,-2.8,1.7,-2.7,0.4,-0.9,-0.2,-2.2,-1.1,-0.8,-2.7,-2.3,-6.4,-2.4")
local RAW_MAMS_RUN2          = split("-3.3,-3.4,-1.8,-4.4,1.1,-4.7,2.6,-5.8,4.8,-2.8,1.7,-2.7,2.4,-0.8,-0.2,-2.2,-2.8,-0.6,-2.7,-2.3,-6.4,-2.4")
local RAW_GRUB1              = split("-3,0,-3,-2,0,-4,3,-2,3,0,0,-2")
local RAW_GRUB2              = split("-3,0,-3,-2,0,-2,3,-2,3,0,0,0")
local RAW_TIARA              = split("-1.2,-2.6,-2,-1.8,-0.5,0,-1.1,0,-3.8,-0.4,-3,-1.4,-3.5,-1.9,-5,-1.9,-5.5,-1.4,-4.1,1.6,4,1.6,5.5,-1.4,5,-1.9,3.5,-1.9,3,-1.4,3.8,-0.4,1.1,0,0.5,0,2,-1.8,1.2,-2.6")
local RAW_CROWN              = split("-4,-4,-2,-2,0,-4,2,-2,4,-4,4,2,-4,2,-4,-4")

local earth_poly = {}
for i = 0, 23 do
    local a = i / 24
    add(earth_poly, cos(a) * 29)
    add(earth_poly, sin(a) * 29)
end

local S = {}
local host = nil

local function new_ent()
    return {
        x = 0, y = 0, r = 0, d = 1, fr = 1, enabled = true,
        dx = 0, dy = 0, dr = 0,
    }
end

local function zoom(e, depth)
    local d = e[depth or "z"]
    local x1 = (e.x / d) * 128
    local y1 = (e.y / d) * 128
    return x1, y1
end

local function cvd(xs, c)
    local z = {}
    for i = 1, #xs do
        add(z, mid(-c, xs[i], c))
    end
    return z
end

local function sphp2(x, y, str)
    local d = disto(x, y)
    if d > S.ddz then
        local z = (d - S.ddz) / (str - S.ddz)
        x = x / (1 + z)
        y = y / (1 + z)
    end
    return x, y
end

local function sphp(x, y)
    local d = disto(x, y)
    if d > S.ddz then
        local z = (d - S.ddz) / (S.dst - S.ddz)
        x = x / (1 + z)
        y = y / (1 + z)
    end
    return x, y
end

local function sph(ps)
    local os = {}
    local ddz_local = 16
    for i = 1, #ps, 2 do
        local x, y = ps[i], ps[i + 1]
        local d = disto(x, y)
        if d > ddz_local then
            local z = (d - ddz_local) / (S.dst - ddz_local)
            x = x / (1 + z)
            y = y / (1 + z)
        end
        add(os, x)
        add(os, y)
    end
    return os
end

local function render_ent_sph(e)
    if e.enabled == false then return end
    renderpoly(sph(pushtransforms(e)), e.c)
end

local function usl(a, b, n)
    n = n or 5
    local segs = {}
    local dx, dy = b.x - a.x, b.y - a.y
    for i = 0, n do
        local t = i / n
        add(segs, { x = a.x + dx * t, y = a.y + dy * t })
    end
    return segs
end

local function make_frame(x1, y1, x2, y2)
    local frame = {}
    frame = tconcat(frame, usl({ x = x1, y = y1 }, { x = x2, y = y1 }))
    frame = tconcat(frame, usl({ x = x2, y = y1 }, { x = x2, y = y2 }))
    frame = tconcat(frame, usl({ x = x2, y = y2 }, { x = x1, y = y2 }))
    frame = tconcat(frame, usl({ x = x1, y = y2 }, { x = x1, y = y1 }))
    frame.c, frame.enabled = 2, true
    return frame
end

local function frame_row(w, h, y1, s, n)
    local x1 = -w / 2
    local x2 = x1 + w
    local y2 = y1 + h
    local frames = {}
    for i = 0, n - 1 do
        local xoff = i * s
        add(frames, make_frame(x1 + xoff, y1, x2 + xoff, y2))
    end
    return frames
end

local function clamppoints(ps)
    local os = {}
    for i = 1, #ps, 2 do
        local x, y = ps[i], ps[i + 1]
        if y > 5 then y = 5 end
        add(os, x)
        add(os, y)
    end
    return os
end

local function resetphis()
    local phi = 0
    for _, text in ipairs(S.ditext) do
        for _, seg in ipairs(text) do
            for _, pair in ipairs(seg) do
                phi = phi + 0.61803398875
                pair.t = phi % 1
            end
        end
    end
    for _, info in ipairs(S.dinoinfo) do
        for _, text in ipairs(info) do
            for _, seg in ipairs(text) do
                for _, pair in ipairs(seg) do
                    phi = phi + 0.61803398875
                    pair.t = phi % 1
                end
            end
        end
    end
    for _, text in ipairs(S.speciestxt) do
        for _, t in ipairs(text) do
            for _, seg in ipairs(t) do
                for _, pair in ipairs(seg) do
                    phi = phi + 0.61803398875
                    pair.t = phi % 1
                end
            end
        end
    end
    for _, text in ipairs(S.pressx) do
        for _, seg in ipairs(text) do
            for _, pair in ipairs(seg) do
                phi = phi + 0.61803398875
                pair.t = phi % 1
            end
        end
    end
    for _, text in ipairs(S.dlock) do
        for _, seg in ipairs(text) do
            for _, pair in ipairs(seg) do
                phi = phi + 0.61803398875
                pair.t = phi % 1
            end
        end
    end
end

local function doparticles()
    local ioff = S.idxs[0] == 1 and 3 or 0
    local layer = S.parts[S.idxs[S.yidx] + 1 + ioff]
    if not layer then return end
    for part in all(layer) do
        part.t = part.t - 1
        if part.t < 0 then
            del(layer, part)
        end
        if part.type == "line" then
            part.a = part.a + (part.dr or 0)
        end
        if part.g then
            part.dy = part.dy + part.g
            -- local a = atan2(part.x, part.y)
            -- part.dx = part.dx + cos(a + 0.5) * part.g
            -- part.dy = part.dy + sin(a + 0.5) * part.g
        end
        part.x = part.x + part.dx
        part.y = part.y + part.dy
        part.dx = part.dx * (part.f or 1)
        part.dy = part.dy * (part.f or 1)
    end
end

-- =========================================================================
-- Menu init / update / draw
-- =========================================================================

local function cur_dino_idx()
    return (S.idxs[0] == 1) and 3 or S.idxs[1]
end

local function build_mode_buttons(dino)
    local has_rex  = S.ru[dino] and true or false
    local has_diam = S.du[dino] and true or false
    local list = {
        { id = "hatchling", l1 = "hatchling", l2 = "mode",  desc = "eat up before the big one", frame_c = 2,  locked = false },
        { id = "rex",       l1 = "rex",       l2 = "mode",  desc = "all asteroids are deadly",  frame_c = 2,  locked = not has_rex },
    }
    if has_diam then
        add(list, { id = "diamond", l1 = "diamond", l2 = "mode", desc = "score extra in sudden death", frame_c = 2, locked = false })
    end
    if has_rex then
        add(list, { id = "rex_scene", l1 = "rex win", l2 = "scene", desc = "replay rex cutscene", frame_c = 13, locked = false })
    end
    if has_diam then
        add(list, { id = "diam_scene", l1 = "diamond win", l2 = "scene", desc = "replay diamond cutscene", frame_c = 13, locked = false })
    end
    return list
end

local function sync_mode_row()
    local dino = cur_dino_idx()
    local key = dino .. ":" .. tostring(S.ru[dino] and true or false) .. ":" .. tostring(S.du[dino] and true or false)
    if key == S.mode_row_key then return end
    S.mode_row_key = key

    S.mode_btns = build_mode_buttons(dino)
    S.mframes = frame_row(49, 32, 44, S.bwps[2], #S.mode_btns)
    S.dbtext = {}
    S.ditext = {}
    for i, b in ipairs(S.mode_btns) do
        local x = S.bwps[2] * (i - 1)
        S.mframes[i].c = b.frame_c
        S.mframes[i].enabled = true
        add(S.dbtext, cvstring(b.l1, x, 12, 13, 1))
        add(S.dbtext, cvstring(b.l2, x, 18, 13, 1))
        add(S.ditext, cvstring(b.desc, x, 38, 13, 1))
    end
    if S.idxs[2] >= #S.mode_btns then
        S.idxs[2] = #S.mode_btns - 1
        S.pidxs[2] = S.idxs[2]
        S.xoffs[2] = S.bwps[2] * S.idxs[2]
    end
end

local function init_menu()
    S.ddz = 32
    S.dst = 128

    S.xoffs = { [0] = 0, 0, 0 }
    S.bws   = { [0] = 68, 48, 0 }
    S.bwps  = { [0] = 62, 80, 62, 0 }

    S.pidxs = { [0] = 0, 0, 0 }
    S.idxs  = { [0] = 0, 0, 0 }
    S.yidx, S.pyidx = 0, 0

    S.pct = 1
    S.movetype = "x"
    S.moving = false
    S.start_t = 0
    S.yoff = -148
    S.input_buf = {}

    S.t = 0
    S.dx = 0

    S.p1text = {}
    S.dbtext = {}
    S.ditext = {}
    S.earths = {}
    S.parts = { {}, {}, {}, {} }
    S.pressx = {}
    S.bscore, S.oscore, S.sscore, S.mscore = 0, 0, 0, 0
    S.anims = {}

    S.bronto = new_ent()
    S.bronto.frames = { S.bronto_idle, S.bronto_run1, S.bronto_run2 }
    S.bronto.c = 15
    S.bronto.x0, S.bronto.y0 = -20, 6
    S.bronto.s, S.bronto.rcr = 0.25, 8
    add(S.anims, S.bronto)

    S.bronto_crown = {
        x = 0, y = 0, r = 0, enabled = (S.du[0] or S.ru[0]) and true or false,
        fr = S.du[0] and 2 or 1, frames = { RAW_CROWN, RAW_TIARA }, c = 7,
    }
    addchild(S.bronto, S.bronto_crown)
    S.bronto_crown.x = -2
    S.bronto_crown.y = -20

    S.tree = new_ent()
    S.tree.frames = { RAW_TREEPTS }
    S.tree.c, S.tree.t = 10, 0
    S.tree.x0, S.tree.y0 = 5, 5
    add(S.anims, S.tree)

    S.ovi = new_ent()
    S.egg = new_ent()
    S.ovi.frames = { RAW_OVI_IDLE, RAW_OVI_RUN1, RAW_OVI_RUN2 }
    S.egg.frames = { RAW_EGGPTS }
    S.ovi.s = 0.75
    S.ovi.x0 = 80
    S.ovi.rcr = 4
    S.egg.x0 = S.bwps[1] + 30
    S.ovi.c = 15
    S.egg.c = 7
    S.ovi.y0 = 10
    S.egg.y0 = -32
    S.egg.dy = 0.5
    S.egg.enabled = false
    add(S.anims, S.ovi)
    add(S.anims, S.egg)

    S.ovi_crown = {
        x = 0, y = 0, r = 0, enabled = (S.du[1] or S.ru[1]) and true or false,
        fr = S.du[1] and 2 or 1, frames = { RAW_CROWN, RAW_TIARA }, c = 7,
    }
    addchild(S.ovi, S.ovi_crown)
    S.ovi_crown.x = 7
    S.ovi_crown.y = -17

    S.ptero = new_ent()
    S.ptero.frames = { RAW_PTEROPTS1, RAW_PTEROPTS2 }
    S.ptero.x0, S.ptero.y0 = S.bwps[1], -20
    S.ptero.dx, S.ptero.t = 1, 0
    add(S.anims, S.ptero)

    S.spino = new_ent()
    S.spino.frames = {
        RAW_SPINO_IDLE, RAW_SPINO_CATCH,
        RAW_SPINO_WALKIN_DOWN, RAW_SPINO_WALKIN_UP,
        RAW_SPINO_WALKOUT_DOWN, RAW_SPINO_WALKOUT_UP,
    }
    S.spino.x0, S.spino.y0 = 80 * 2, 11
    S.spino.s = 0.75
    S.spino.c = 15
    S.spino.cf = {}
    S.spino.jaw = new_ent()
    addchild(S.spino, S.spino.jaw)
    S.spino.jaw.x, S.spino.jaw.y = 0, -12
    S.spino_crown = {
        x = 0, y = 0, r = 0, enabled = (S.du[2] or S.ru[2]) and true or false,
        fr = S.du[2] and 2 or 1, frames = { RAW_CROWN, RAW_TIARA }, c = 7,
    }
    addchild(S.spino.jaw, S.spino_crown)
    S.spino_crown.x = 1
    S.spino_crown.y = -4
    S.sfs = {}
    S.sfish_t = 0
    add(S.anims, S.spino)

    S.mam1 = new_ent()
    S.mam1.frames = { RAW_MAMS_IDLE, RAW_MAMS_RUN1, RAW_MAMS_RUN2 }
    S.mam1.x0, S.mam1.y0 = -20, 10
    S.mam1.d, S.mam1.c = 1, 3
    S.mam1.s, S.mam1.rcr = 0.45, 4
    S.mam1.gr, S.mam1.state = true, "idle"
    add(S.anims, S.mam1)

    S.mam1_crown = {
        x = 0, y = 0, r = 0, enabled = (S.du[3] or S.ru[3]) and true or false,
        fr = S.du[3] and 2 or 1, frames = { RAW_CROWN, RAW_TIARA }, c = 7,
    }
    addchild(S.mam1, S.mam1_crown)
    S.mam1_crown.x = 0
    S.mam1_crown.y = -12

    S.mam2 = new_ent()
    S.mam2.frames = { RAW_MAMS_IDLE, RAW_MAMS_RUN1, RAW_MAMS_RUN2 }
    S.mam2.x0, S.mam2.y0 = 20, 10
    S.mam2.d, S.mam2.c = -1, 10
    S.mam2.s, S.mam2.rcr = 0.45, 4
    S.mam2.gr, S.mam2.state = true, "idle"
    add(S.anims, S.mam2)

    S.mam2_crown = {
        x = 0, y = 0, r = 0, enabled = (S.du[3] or S.ru[3]) and true or false,
        fr = S.du[3] and 2 or 1, frames = { RAW_CROWN, RAW_TIARA }, c = 7,
    }
    addchild(S.mam2, S.mam2_crown)
    S.mam2_crown.x = 0
    S.mam2_crown.y = -12

    S.grub = new_ent()
    S.grub.frames = { RAW_GRUB1, RAW_GRUB2 }
    S.grub.x0, S.grub.y0 = 0, 10
    S.grub.c, S.grub.fr = 7, 2
    S.grub.scale, S.grub.enabled = 0.1, false
    S.grub.t, S.grub.hpm, S.grub.hp = 0, 40, 40
    add(S.anims, S.grub)

    S.mphase = "pause"
    S.mpause_t = 105
    S.m_eater, S.m_chaser, S.m_bumped = nil, nil, nil

    local speciescolor = 3
    S.speciestxt = { {}, {}, {}, {} }
    add(S.speciestxt[1], cvstring("brontosaurus", 0, -56, speciescolor, 2))
    add(S.speciestxt[1], cvstring("herbivore", 0, -50, 13, 1))
    add(S.speciestxt[2], cvstring("oviraptor", 80, -56, speciescolor, 2))
    add(S.speciestxt[2], cvstring("egg-i-vore", 80, -50, 13, 1))
    add(S.speciestxt[3], cvstring("spinosaurus", 160, -56, speciescolor, 2))
    add(S.speciestxt[3], cvstring("fish-i-vore", 160, -50, 13, 1))
    add(S.speciestxt[4], cvstring("mammals", 0, -56, speciescolor, 2))
    add(S.speciestxt[4], cvstring("omnivore", 0, -50, 13, 1))

    S.dinoinfo = {}
    local dd = {
        split("eats plants (slowly),t-rex is deadly,death resets score multiplier"),
        split("catches dropped eggs,volcano is annoying,miss resets score multiplier"),
        split("snag flying fish,the megalodon lurks,lose fish on death or direct hit"),
    }
    for xidx, txt in ipairs(dd) do
        local dino = {}
        for yi, val in ipairs(txt) do
            add(dino, cvstring(val, -80 + xidx * 80, 24 + yi * 6, 13, 1))
        end
        add(S.dinoinfo, dino)
    end
    local mdino = { "eat grubs!", "t-rex is here too", "play nice" }
    local md = {}
    for idx, val in ipairs(mdino) do
        add(md, cvstring(val, 0, 24 + idx * 6, 13, 1))
    end
    add(S.dinoinfo, md)

    add(S.p1text, cvstring("one player", 0, -64, 13, 1))
    add(S.p1text, cvstring("two players", S.bwps[2], -64, 13, 1))

    S.okplay = cvstring("press x", 0, 48, 13, 1)
    S.lockedrex = cvstring("locked! beat rex score", 0, 48, 8, 1)
    S.pressx[1] = S.okplay

    S.dlock = {}
    S.lockedovi = cvstring("locked! beat bronto rex score", 0, 48, 8, 1)
    S.lockedspin = cvstring("locked! beat ovi rex score", 0, 48, 8, 1)
    S.blanktxt = cvstring("", 0, 48, 8, 1)
    S.dlock[1] = S.blanktxt

    for i = 0, 2 do
        add(S.earths, usl({ x = -32 + S.bwps[1] * i, y = 10 }, { x = 32 + S.bwps[1] * i, y = 10 }, 10))
    end

    S.pframes = frame_row(49, 16, -62, S.bwps[2], 2)
    S.dframes = frame_row(64, 64, -32, S.bwps[1], 3)
    S.mode_row_key = nil
    sync_mode_row()

    S.introd = 30
    for a in all(S.anims) do
        a.x = a.x0 - S.xoffs[1]
        a.y = a.y0 - S.yoff
    end
    sfx(20)
end

local function sync_headgear(ent, idx)
    local has_diam = S.du[idx] and true or false
    local has_rex  = S.ru[idx] and true or false
    ent.enabled = has_diam or has_rex
    ent.fr = has_diam and 2 or 1
    ent.c = has_diam and 1 or 7
end

local function update_menu()
    S.t = S.t + 1

    if S.t <= S.introd then
        local pct = easeoutcubic(S.t / S.introd)
        local starty = -148
        local endy = -32
        S.yoff = starty + (endy - starty) * pct

        local opct = (S.t - 1) / S.introd
        local dpct = opct - pct
        for star in all(S.stars) do
            star.y = star.y + dpct * 10
        end
    end

    -- Sync Rex Mode (crown) & Diamond (tiara) unlock headgear & mode row
    sync_headgear(S.bronto_crown, 0)
    sync_headgear(S.ovi_crown, 1)
    sync_headgear(S.spino_crown, 2)
    sync_headgear(S.mam1_crown, 3)
    sync_headgear(S.mam2_crown, 3)
    sync_mode_row()

    -- Bronto preview animation
    if S.yidx == 1 and S.idxs[1] == 0 and S.idxs[0] == 0 then
        local dx = S.bronto.x0 - S.tree.x0
        S.bronto.d = sgn(dx) * -1
        if abs(dx) > 12 then
            S.bronto.x0 = mid(S.bronto.x0, S.bronto.x0 - S.bronto.s * sgn(dx), S.tree.x0)
            if S.t % S.bronto.rcr < S.bronto.rcr / 2 then
                S.bronto.fr = 2
            else
                S.bronto.fr = 3
            end
        else
            S.bronto.fr = 1
            S.tree.t = S.tree.t + 1 / 60
            S.tree.r = rndr(-0.01, 0.01)
            S.tree.frames = { clamppoints(translate(RAW_TREEPTS, 0, -S.tree.t * 25), S.tree.t) }
            if S.t % 8 == 0 then
                for i = 1, 2 do
                    local a = rnd()
                    local m = rnd()
                    local lp = {
                        x = S.bronto.x0 + 1 * S.bronto.d,
                        y = S.bronto.y0 - 14,
                        t = 12,
                        c = S.tree.c,
                        type = "line",
                        dr = rndr(-0.04, 0.04),
                        d = rndr(0.7, 1.4),
                        a = a,
                        -- dx = cos(a) * m, dy = sin(a) * m,
                        dx = rndr(-1,1), dy = rndr(-1,1),
                        f = 0.8,
                        g = 0.25,
                    }
                    add(S.parts[S.idxs[S.yidx] + 1], lp)                    
                end
            end
        end
        if S.tree.t > 1 then
            S.tree.t, S.tree.r, S.tree.y0 = 0, 0, 5
            S.tree.frames = { RAW_TREEPTS }
            local newt = rndr(-26, 26)
            while abs(S.bronto.x0 - newt) < 12 do
                newt = rndr(-26, 26)
            end
            S.tree.x0 = newt

            S.bscore = S.bscore + 1
            local tp = {
                x = S.bronto.x0,
                y = S.bronto.y0 - 20,
                t = 30,
                c = 10,
                dx = 0,
                dy = -3,
                f = 0.8,
                type = "text",
                label = "+" .. S.bscore,
            }
            add(S.parts[S.idxs[S.yidx] + 1], tp)
        end
    end

    -- Oviraptor preview animation
    if S.yidx == 1 and S.idxs[1] == 1 then
        S.ptero.t = S.ptero.t + 0.005
        S.ptero.px0 = S.ptero.x0
        S.ptero.x0 = S.bwps[2] + 16 + cos(S.ptero.t) * 32
        S.ptero.scale = (cos(S.ptero.t + 0.25) + 1) / 2
        S.ptero.d = (S.ptero.px0 - S.ptero.x0 > 0) and -1 or 1
        S.ptero.fr = (S.t % 8 > 3) and 1 or 2

        if S.egg.enabled then
            S.egg.r = S.egg.r + 0.01
            S.egg.y0 = S.egg.y0 + S.egg.dy
            local dx = S.ovi.x0 - S.egg.x0
            S.ovi.d = sgn(dx) * -1
            if abs(dx) > 8 then
                S.ovi.x0 = mid(S.ovi.x0, S.ovi.x0 - S.ovi.s * sgn(dx), S.egg.x0)
                if S.t % S.ovi.rcr < S.ovi.rcr / 2 then
                    S.ovi.fr = 2
                else
                    S.ovi.fr = 3
                end
            else
                S.ovi.fr = 1
            end
        else
            S.ovi.fr = 1
        end
        if S.egg.y0 > -4 and S.egg.enabled then
            S.egg.enabled = false
            local nextx = S.bwps[2] + rnd() * 32
            while abs(S.ovi.x0 - nextx) < 16 do
                nextx = S.bwps[2] + rnd() * 32
            end
            S.egg.x0 = nextx
            S.egg.y0 = S.ptero.y0

            S.oscore = S.oscore + 1
            local tp = {
                x = S.ovi.x0 - S.xoffs[1],
                y = S.ovi.y0 - 16 - S.yoff,
                t = 30,
                c = 9,
                dx = 0,
                dy = -3,
                f = 0.8,
                type = "text",
                label = "+" .. S.oscore,
            }
            add(S.parts[S.idxs[S.yidx] + 1], tp)
        end
        if S.ptero.d == 1 and S.egg.enabled == false then
            if abs(S.ptero.x0 - S.egg.x0) < 1 then
                S.egg.enabled = true
            end
        end
    end

    -- Spinosaurus preview animation
    if S.yidx == 1 and S.idxs[1] == 2 then
        local scx = S.bwps[1] * 2
        S.sfish_t = S.sfish_t + 1
        if #S.sfs == 0 and S.sfish_t > 20 then
            S.sfish_t = 0
            local target_x = rndr(scx - 12, scx + 14)
            while abs(S.spino.x0 - target_x) < 10 do
                target_x = rndr(scx - 12, scx + 14)
            end
            local fdx = rndr(-0.16, 0.16)
            local start_x = mid(scx - 22, target_x - fdx * 48, scx + 22)
            local nf = new_ent()
            nf.frames = { RAW_FISH_IDLE }
            nf.c = 3
            nf.x0, nf.y0 = start_x, 10
            nf.dx, nf.dy = fdx, rndr(-2.25, -2.0)
            nf.r, nf.dr = rnd(), rndr(-0.05, 0.05)
            nf.scale = 0.2
            nf.t = 0
            add(S.sfs, nf)

            -- Water splash droplets as the fish leaps out
            for i = 1, 5 do
                add(S.parts[S.idxs[S.yidx] + 1], {
                    x = start_x - S.xoffs[1],
                    y = 10 - S.yoff,
                    dx = rndr(-1, 1),
                    dy = rndr(-2.2, -0.8),
                    f = 0.9,
                    g = 0.25,
                    t = 8,
                    c = 12,
                    type = "point",
                })
            end
        end

        for fish in all(S.sfs) do
            fish.t = fish.t + 1
            fish.scale = mid(0.2, fish.t / 8, 1)
            fish.dy = fish.dy + 0.075
            fish.x0 = fish.x0 + fish.dx
            fish.y0 = fish.y0 + fish.dy
            fish.r = fish.r + fish.dr
        end

        S.spino.d = 1
        local running = false
        local mouth_open = false
        local move_dir = 0

        if #S.sfs > 0 then
            local tf = S.sfs[1]
            local desired_x = mid(scx - 14, tf.x0 - 1.5, scx + 14)
            local dx = S.spino.x0 - desired_x
            if abs(dx) > 1.5 then
                running = true
                move_dir = -sgn(dx)
                S.spino.x0 = mid(S.spino.x0, S.spino.x0 - S.spino.s * sgn(dx), desired_x)
            end
            if tf.t > 12 then
                mouth_open = true
            end
        end

        -- Catch falling fish into Spino's mouth
        for fish in all(S.sfs) do
            if fish.dy > 0 and fish.y0 >= S.spino.y0 - 15 and abs((S.spino.x0 + 1.5) - fish.x0) < 6 then
                del(S.sfs, fish)
                if #S.spino.cf < 20 then
                    local f = new_ent()
                    f.x, f.y, f.r, f.frames, f.scale = S.spino.x, S.spino.y, rnd(), { RAW_FISH_IDLE }, 0.5
                    f.c = 3
                    addchild(S.spino.jaw, f)
                    f.x = 4 + 8 * rnd()
                    f.y = rnd() * 3
                    add(S.spino.cf, f)
                end

                S.sscore = S.sscore + 1
                local layer = S.parts[S.idxs[S.yidx] + 1]
                for particle in all(layer) do
                    if particle.id == "fish" then
                        del(layer, particle)
                    end
                end
                add(layer, {
                    x = fish.x0 - S.xoffs[1],
                    y = fish.y0 - 4 - S.yoff,
                    t = 30,
                    c = 10,
                    dx = 0,
                    dy = -3,
                    f = 0.8,
                    type = "text",
                    id = "fish",
                    label = tostring(S.sscore),
                })

                S.sfish_t = -15
                running = false
                mouth_open = false
            elseif fish.y0 > 12 then
                del(S.sfs, fish)
                S.sfish_t = 0
            end
        end

        local rst = (running and 1 or 0) + (mouth_open and 2 or 0)
        local rframe
        if move_dir < 0 then
            rframe = (S.t % 8 < 4) and 0 or 2
        else
            rframe = (S.t % 4 < 2) and 0 or 2
        end
        if rst == 0 then S.spino.fr = 1; S.spino.jaw.r = 0 end
        if rst == 1 then S.spino.fr = 3 + rframe; S.spino.jaw.r = 0 end
        if rst == 2 then S.spino.fr = 2; S.spino.jaw.r = 0.2 end
        if rst == 3 then S.spino.fr = 4 + rframe; S.spino.jaw.r = 0.2 end
    end

    -- Mammals (2P) preview animation
    if S.yidx == 1 and S.idxs[0] == 1 then
        local mams = { S.mam1, S.mam2 }
        local mlayer = S.parts[4]

        local function spawn_grub_part()
            local va = 0.25 + rndr(-0.12, 0.12)
            add(mlayer, {
                x = S.grub.x0 - S.xoffs[1],
                y = S.grub.y0 - 2 - S.yoff,
                dx = cos(va) * 2,
                dy = sin(va) * 2,
                f = 0.9,
                t = 10,
                c = 7,
                type = "line",
                a = rnd(),
                dr = rndr(-0.04, 0.04),
                d = rndr(0.7, 1.4),
            })
        end

        if S.mphase == "pause" then
            S.mam1.state, S.mam2.state = "idle", "idle"
            S.mpause_t = S.mpause_t + 1
            if S.mpause_t >= 90 then
                -- Pick a grub position in the middle third [-10, 10] with a clear race winner
                local best_x = 0
                local best_score = -999
                for i = 1, 20 do
                    local cand = rndr(-10, 10)
                    local d1 = abs(S.mam1.x0 - cand)
                    local d2 = abs(S.mam2.x0 - cand)
                    local dmin = (d1 < d2) and d1 or d2
                    local ddiff = abs(d1 - d2)
                    if dmin >= 6 and ddiff >= 8 then
                        best_x = cand
                        break
                    end
                    local sc = ddiff + (dmin >= 5 and 20 or dmin)
                    if sc > best_score then
                        best_score = sc
                        best_x = cand
                    end
                end
                S.grub.x0, S.grub.y0 = best_x, 10
                S.grub.t = 0
                S.grub.hp = S.grub.hpm
                S.grub.scale = 0.1
                S.grub.fr = 2
                S.grub.d = (rnd() > 0.5) and 1 or -1
                S.grub.enabled = true
                S.m_eater, S.m_chaser, S.m_bumped = nil, nil, nil
                S.mphase = "rise"
            end
        elseif S.mphase == "rise" then
            S.mam1.state, S.mam2.state = "idle", "idle"
            S.grub.t = S.grub.t + 1
            S.grub.scale = mid(0.1, S.grub.t / 15, 1)
            S.grub.fr = 2
            if S.grub.t >= 15 then
                S.grub.scale = 1
                S.mphase = "chase"
            end
        elseif S.mphase == "chase" then
            S.grub.fr = flr(S.t / 10) % 2 + 1
            if not S.m_eater then
                S.grub.x0 = mid(-10, S.grub.x0 + S.grub.d * 0.08, 10)
                for m in all(mams) do
                    local diff = S.grub.x0 - m.x0
                    if abs(diff) <= 3 then
                        S.m_eater = m
                        S.m_chaser = (m == S.mam1) and S.mam2 or S.mam1
                        m.state = "idle"
                        m.dx = 0
                    else
                        m.d = sgn(diff)
                        if m.gr then
                            m.dx = m.dx + m.d * m.s
                        end
                        m.state = "run"
                    end
                end
            else
                -- First player eats while second player charges in to bump them
                local eater = S.m_eater
                local chaser = S.m_chaser
                eater.state = "idle"
                eater.dx = 0
                if S.grub.x0 ~= eater.x0 then
                    eater.d = sgn(S.grub.x0 - eater.x0)
                end
                if S.t % 2 == 0 then
                    spawn_grub_part()
                end

                local cdiff = eater.x0 - chaser.x0
                if cdiff ~= 0 then
                    chaser.d = sgn(cdiff)
                end
                if chaser.gr then
                    chaser.dx = chaser.dx + chaser.d * chaser.s
                end
                chaser.state = "run"

                -- Crash collision (momentum swap + upward launch like cart_game)
                if abs((eater.x0 + eater.dx) - (chaser.x0 + chaser.dx)) < 4.5 then
                    local impact_dx = chaser.dx
                    if abs(impact_dx) < 0.8 then
                        impact_dx = chaser.d * 1.2
                    end
                    eater.dx = impact_dx * 3.0
                    chaser.dx = 0
                    eater.gr, chaser.gr = false, false
                    eater.dy = -6
                    chaser.dy = -5
                    eater.state, chaser.state = "idle", "idle"
                    S.m_bumped = eater
                    S.m_eater = chaser
                    S.m_chaser = nil
                    S.mphase = "eat"
                end
            end
        elseif S.mphase == "eat" then
            S.grub.fr = flr(S.t / 10) % 2 + 1
            if S.m_bumped then
                S.m_bumped.state = "idle"
            end
            local eater = S.m_eater
            if eater.gr then
                local diff = S.grub.x0 - eater.x0
                if abs(diff) > 3 then
                    eater.d = sgn(diff)
                    eater.dx = eater.dx + eater.d * eater.s
                    eater.state = "run"
                else
                    eater.state = "idle"
                    eater.dx = 0
                    if diff ~= 0 then
                        eater.d = sgn(diff)
                    end
                    S.grub.hp = S.grub.hp - 1
                    if S.t % 2 == 0 then
                        spawn_grub_part()
                    end
                    if S.grub.hp <= 0 then
                        S.grub.enabled = false
                        S.mscore = S.mscore + 1
                        add(mlayer, {
                            x = S.grub.x0 - S.xoffs[1],
                            y = S.grub.y0 - 12 - S.yoff,
                            t = 30,
                            c = S.grub.c,
                            dx = 0,
                            dy = -3,
                            f = 0.8,
                            type = "text",
                            label = "+" .. S.mscore,
                        })
                        S.mphase = "pause"
                        S.mpause_t = 0
                    end
                end
            else
                eater.state = "idle"
            end
        end

        -- Integrate mammal physics & run animations
        for m in all(mams) do
            if not m.gr then
                m.dy = m.dy + 1
                m.y0 = m.y0 + m.dy
                if m.y0 >= 10 then
                    m.y0 = 10
                    m.dy = 0
                    m.gr = true
                    if m == S.m_bumped and m.x0 ~= 0 then
                        m.d = (m.x0 < 0) and 1 or -1
                    end
                end
            end

            m.x0 = m.x0 + m.dx
            if m.x0 < -24 then
                m.x0 = -24
                m.dx = 0
            elseif m.x0 > 24 then
                m.x0 = 24
                m.dx = 0
            end
            m.dx = m.dx * (m.gr and 0.75 or 0.84)

            if m.gr and m.state == "run" then
                m.fr = (S.t % m.rcr < m.rcr / 2) and 2 or 3
                m.y0 = 10 - abs(sin(m.x0 * 0.08)) * 1.2
            else
                m.fr = 1
                if m.gr then m.y0 = 10 end
            end
        end
    end

    -- Buffer navigation inputs so presses during transitions aren't dropped
    if S.t > S.introd then
        if btnp(RIGHT) and #S.input_buf < 4 then add(S.input_buf, RIGHT) end
        if btnp(LEFT)  and #S.input_buf < 4 then add(S.input_buf, LEFT)  end
        if btnp(DOWN)  and #S.input_buf < 4 then add(S.input_buf, DOWN)  end
        if btnp(UP)    and #S.input_buf < 4 then add(S.input_buf, UP)    end
        if btnp(BTN_X) and #S.input_buf < 4 then add(S.input_buf, BTN_X) end
    end

    local nav_cmd = nil
    if not S.moving and S.t > S.introd and #S.input_buf > 0 then
        nav_cmd = M.deli(S.input_buf, 1)
    end

    -- Navigation buttons
    if nav_cmd == RIGHT then
        local lastxidx = (S.yidx == 1) and ((S.idxs[0] == 1) and 0 or 2) or 1
        if S.yidx == 2 then
            lastxidx = #S.mode_btns - 1
        end
        if S.idxs[S.yidx] < lastxidx then
            S.moving = true
            S.movetype = "x"
            S.start_t = S.t
            S.pidxs[S.yidx] = S.idxs[S.yidx]
            S.idxs[S.yidx] = S.idxs[S.yidx] + 1
            sfx(16)
        else
            sfx(17)
            S.input_buf = {}
        end
        if S.yidx == 0 or S.yidx == 1 then
            S.idxs[2] = 0
            S.pidxs[2] = 0
            S.xoffs[2] = 0
        end
        resetphis()
    elseif nav_cmd == LEFT then
        if S.idxs[S.yidx] > 0 then
            S.moving = true
            S.movetype = "x"
            S.start_t = S.t
            S.pidxs[S.yidx] = S.idxs[S.yidx]
            S.idxs[S.yidx] = S.idxs[S.yidx] - 1
            sfx(16)
        else
            sfx(17)
            S.input_buf = {}
        end
        if S.yidx == 0 or S.yidx == 1 then
            S.idxs[2] = 0
            S.pidxs[2] = 0
            S.xoffs[2] = 0
        end
        resetphis()
    elseif nav_cmd == DOWN then
        if S.yidx < 2 then
            local locked = false
            if S.yidx == 1 then
                if S.idxs[1] == 1 and not S.ru[0] then locked = true end
                if S.idxs[1] == 2 and not S.ru[1] then locked = true end
            end
            if not locked then
                S.moving = true
                S.movetype = "y"
                S.start_t = S.t
                S.pyidx = S.yidx
                S.yidx = S.yidx + 1
                sfx(16)
            else
                sfx(17)
                S.input_buf = {}
            end
        else
            sfx(17)
            S.input_buf = {}
        end
        resetphis()
    elseif nav_cmd == UP then
        if S.yidx > 0 then
            S.moving = true
            S.movetype = "y"
            S.start_t = S.t
            S.pyidx = S.yidx
            S.yidx = S.yidx - 1
            sfx(16)
        else
            sfx(17)
            S.input_buf = {}
        end
        resetphis()
    end

    -- Dino locked text
    do
        local dino = S.idxs[1]
        S.dlock[1] = S.blanktxt
        if dino == 1 and not S.ru[0] then S.dlock[1] = S.lockedovi end
        if dino == 2 and not S.ru[1] then S.dlock[1] = S.lockedspin end
    end

    -- Mode locked text
    if S.yidx == 2 and not S.moving then
        local cur = S.mode_btns[S.idxs[2] + 1]
        S.pressx[1] = (cur and cur.locked) and S.lockedrex or S.okplay
    end

    if nav_cmd == BTN_X then
        resetphis()
        if S.yidx == 2 then
            local dino = cur_dino_idx() + 1
            local cur = S.mode_btns[S.idxs[2] + 1]
            if cur then
                if cur.id == "rex_scene" then
                    host.load("crown", tostring(dino))
                    return
                elseif cur.id == "diam_scene" then
                    host.load("diamond", tostring(dino))
                    return
                elseif cur.id == "hatchling" then
                    host.load("super-extinction-event", dino .. ",0")
                    return
                elseif cur.id == "rex" then
                    if not cur.locked then
                        host.load("super-extinction-event", dino .. ",1")
                        return
                    else
                        sfx(17)
                        S.input_buf = {}
                    end
                elseif cur.id == "diamond" then
                    host.load("super-extinction-event", dino .. ",2")
                    return
                end
            end
        end

        local locked = false
        if S.idxs[1] == 1 and not S.ru[0] then locked = true end
        if S.idxs[1] == 2 and not S.ru[1] then locked = true end

        if S.yidx == 0 or (S.yidx == 1 and not locked) then
            S.moving = true
            S.movetype = "y"
            S.start_t = S.t
            S.pyidx = S.yidx
            S.yidx = S.yidx + 1
            sfx(16)
        elseif S.yidx == 1 and locked then
            sfx(17)
            S.input_buf = {}
        end
    end

    if S.moving then
        local d = S.pidxs[S.yidx] - S.idxs[S.yidx]
        local dy = S.pyidx - S.yidx
        S.pct = (S.t - S.start_t) / 8
        if S.pct > 1 then
            S.pct = 1
            S.moving = false
        end
        S.pct = easeoutcubic(S.pct)
        if S.movetype == "x" then
            local hpad = S.bwps[S.yidx]
            S.xoffs[S.yidx] = hpad * S.idxs[S.yidx] + d * hpad * (1 - S.pct)
        end
        if S.movetype == "y" then
            S.yoff = 32 * S.yidx + dy * 32 * (1 - S.pct) - 32
        end
    end

    -- Two player forces dino index 0 (Mammals)
    if S.idxs[0] == 1 then
        S.idxs[1] = 0
        S.xoffs[1] = 0
    end
    sync_mode_row()

    for a in all(S.anims) do
        a.x = a.x0 - S.xoffs[1]
        a.y = a.y0 - S.yoff
    end
    for fish in all(S.sfs) do
        fish.x = fish.x0 - S.xoffs[1]
        fish.y = fish.y0 - S.yoff
    end

    doparticles()
end

local function draw_menu()
    local is1p = (S.idxs[0] == 0)

    -- 1P/2P frames
    if S.yidx == 0 then
        for frame in all(S.pframes) do
            color(2)
            line()
            for pair in all(frame) do
                local x, y = sphp(pair.x - S.xoffs[0], pair.y - S.yoff)
                line(x, y)
            end
        end
    end

    -- Grounding lines
    local er = is1p and S.earths or { S.earths[1] }
    for e in all(er) do
        color(2)
        line()
        for pair in all(e) do
            local x, y = sphp(pair.x - S.xoffs[1], pair.y - S.yoff)
            line(x, y)
        end
    end

    -- Animated preview dinos
    if is1p then
        render_ent_sph(S.tree)
        render_ent_sph(S.ovi)
        render_ent_sph(S.ovi_crown)
        render_ent_sph(S.spino)
        render_ent_sph(S.spino_crown)
        for f in all(S.spino.cf) do
            render_ent_sph(f)
        end
        for fish in all(S.sfs) do
            render_ent_sph(fish)
        end
        render_ent_sph(S.bronto)
        render_ent_sph(S.bronto_crown)
        render_ent_sph(S.egg)
        render_ent_sph(S.ptero)
    else
        render_ent_sph(S.grub)
        render_ent_sph(S.mam1)
        render_ent_sph(S.mam1_crown)
        render_ent_sph(S.mam2)
        render_ent_sph(S.mam2_crown)
    end

    -- Dino carousel frames
    local df = is1p and S.dframes or { S.dframes[1] }
    for frame in all(df) do
        color(2)
        line()
        for pair in all(frame) do
            local x, y = sphp(pair.x - S.xoffs[1], pair.y - S.yoff)
            line(x, y)
        end
    end

    -- Mode frames
    if S.yidx == 2 then
        for frame in all(S.mframes) do
            if frame.enabled then
                color(frame.c)
                line()
                for pair in all(frame) do
                    local x, y = sphp(pair.x - S.xoffs[2], pair.y - S.yoff)
                    line(x, y)
                end
            end
        end
    end

    -- 1P / 2P labels
    if S.yidx == 0 then
        for text in all(S.p1text) do
            color(text.clr or 14)
            for _, seg in ipairs(text) do
                line()
                for pair in all(seg) do
                    local x, y = sphp(pair.x - S.xoffs[0], pair.y - S.yoff)
                    line(x, y)
                end
            end
        end
    end

    -- Species header
    if S.yidx == 1 then
        color(14)
        local is2poff = (S.idxs[0] == 1) and 3 or 0
        for _, text in ipairs(S.speciestxt[S.idxs[1] + 1 + is2poff]) do
            color(text.clr or 14)
            for _, seg in ipairs(text) do
                line()
                for pair in all(seg) do
                    if pair.t < 1 then
                        pair.t = pair.t + 0.05
                    else
                        line(pair.x - S.xoffs[1], pair.y - S.yoff)
                    end
                end
            end
        end
    end

    -- Dino description lines
    if S.yidx == 1 and not S.moving then
        local doff = is1p and 0 or 3
        for text in all(S.dinoinfo[S.idxs[1] + 1 + doff]) do
            color(text.clr or 14)
            for seg in all(text) do
                line()
                for pair in all(seg) do
                    if pair.t < 1 then
                        pair.t = pair.t + 0.15
                    else
                        line(pair.x - S.xoffs[1], pair.y)
                    end
                end
            end
        end
    end

    -- Difficulty button labels & description
    if S.yidx == 2 and not S.moving then
        for text in all(S.dbtext) do
            if text.enabled ~= false then
                color(text.clr or 14)
                for _, seg in ipairs(text) do
                    line()
                    for pair in all(seg) do
                        local x, y = sphp(pair.x - S.xoffs[2], pair.y)
                        line(x, y)
                    end
                end
            end
        end

        local cur_di = S.ditext[S.idxs[S.yidx] + 1]
        if cur_di then
            color(cur_di.clr or 14)
            for _, seg in ipairs(cur_di) do
                line()
                for pair in all(seg) do
                    if pair.t < 1 then
                        pair.t = pair.t + 0.15
                    else
                        line(pair.x - S.xoffs[2], pair.y)
                    end
                end
            end
        end
    end

    -- "press x" or locked message
    if S.yidx == 2 and not S.moving then
        for text in all(S.pressx) do
            if text.clr ~= 8 then
                color((S.t % 7 > 3) and 2 or 13)
            else
                color(8)
            end
            for _, seg in ipairs(text) do
                line()
                for pair in all(seg) do
                    if pair.t < 1 then
                        pair.t = pair.t + 0.15
                    else
                        line(pair.x, pair.y)
                    end
                end
            end
        end
    end

    -- Dino progression locked text
    if S.yidx == 1 and not S.moving then
        for text in all(S.dlock) do
            if text.clr ~= 8 then
                color((S.t % 7 > 3) and 2 or 13)
            else
                color(8)
            end
            for _, seg in ipairs(text) do
                line()
                for pair in all(seg) do
                    if pair.t < 1 then
                        pair.t = pair.t + 0.15
                    else
                        line(pair.x, pair.y)
                    end
                end
            end
        end
    end

    -- Particles
    local ioff = is1p and 0 or 3
    for part in all(S.parts[S.idxs[S.yidx] + 1 + ioff]) do
        if part.type == "line" then
            local x1 = part.x + cos(part.a) * part.d
            local x2 = part.x - cos(part.a) * part.d
            local y1 = part.y + sin(part.a) * part.d
            local y2 = part.y - sin(part.a) * part.d
            line(x1, y1, x2, y2, part.c)
        elseif part.type == "point" then
            local px, py = gpos(part)
            pset(px, py, part.c)
        elseif part.type == "text" then
            local px, py = gpos(part)
            cprint(part.label, px, py, part.c)
        end
    end

    pal(EXT_PAL, 1)
end

-- =========================================================================
-- Intro init / update / draw
-- =========================================================================

local function init_intro()
    S.skips = 0
    S.skip_t = 0
    S.f_t = 0

    S.txts = {}
    S.ntxts = {}
    S.t = 0
    S.pts = {}
    S.ts = {}
    S.ps = {}

    S.state = "prestart"
    S.stst = 0

    S.ppat = 0
    S.pnote = 0
    S.mpct = 0

    S.fadeouttext = false
    S.hitstart = false
    S.ht_t = 0
    S.hitstart_t = 120
    S.hitstarttxt = {}

    S.copytext = { {} }

    S.e = {
        x = 0, y = 0, a = 0, r = 0, s = 0.01, d = 1, c = 2,
        enabled = true, fr = 1, scale = 100,
        frames = { cvd(RAW_EARTH2F, 72 / 100) },
    }

    S.tree = {
        x = 0, y = 0, a = 0, r = 0, d = 1, c = 11,
        enabled = true, scale = 1,
        fr = 1, frames = { translate(RAW_TREEPTS, -8, 0) },
    }

    srand(0)
    local trange = 3000
    for i = 1, 25 do
        local rx = -trange / 2 + rnd() * trange
        local ry = -trange / 2 + rnd() * trange
        add(S.ts, {
            x = 0, y = 0, a = 0, r = 0, d = 1, c = 11,
            enabled = true, scale = 1, rx = rx, ry = ry,
            fr = 1, frames = { translate(RAW_TREEPTS, -rx, -ry) },
        })
    end

    S.bronto = {
        x = -70, y = 0, a = 0, r = 0, d = 1, c = 15,
        enabled = true, scale = 1,
        fr = 1, frames = { S.bronto_idle, S.bronto_run1, S.bronto_run2 },
    }

    for i = 1, 2 do
        add(S.pts, {
            x = -175, y = 0, a = 0, r = 0, d = 1, c = 7,
            enabled = true, scale = 2.5, flap_t = rnd() * 24,
            fr = flr(rnd() * 2 + 1), frames = { RAW_PTEROPTS1, RAW_PTEROPTS2 },
        })
    end
    S.pts[1].frames[1] = translate(RAW_PTEROPTS1, -25, -20)
    S.pts[1].frames[2] = translate(RAW_PTEROPTS2, -25, -20)

    S.pressx_intro = cvstring("press x", 0, 48, 8, 1)

    S.ddz = 32
    S.dst = 128
end

local function update_intro()
    S.t = S.t + 1

    if btn(RIGHT) then S.dst = S.dst + 5 end
    if btn(LEFT) then S.dst = S.dst - 5 end

    if btnp(BTN_X) or btnp(LEFT) or btnp(RIGHT) then
        if astat(54) ~= -1 or (S.state == "munch" or S.state == "start") then
            S.skips = S.skips + 1
            S.skip_t = S.t
            S.ntxts[1] = vstring("press x to skip", 10, 50, 8, 1)
        end
    end

    if S.skips > 1 then
        if btnp(BTN_X) then
            S.e.enabled = false
            sfx(-1)
            music(-1)
            init_menu()
            update_menu()
            S.scene = 2
            return
        end
    end

    if S.skips > 0 and S.t - S.skip_t > 90 then
        S.skips = 0
        S.ntxts[1] = vstring("", 10, 50, 8, 1)
    end

    if S.state == "prestart" then
        sfx(18, 3)
        S.state = "start"
    end

    if S.state == "start" then
        S.bronto.x = S.bronto.x + 0.5
        S.bronto.fr = (S.t % 6 > 2) and 2 or 3
        if S.bronto.x > 0 then
            S.bronto.x = 0
            S.bronto.fr = 1
            S.state = "munch"
            S.stst = S.t
            sfx(41, 3)
        end
    end

    if S.state == "munch" then
        S.bronto.r = rnd() * 0.01
        if S.t % 8 == 0 then
            for i = 1, 2 do
                local a = rnd()
                local m = rnd()
                add(S.ps, {
                    x = -3, y = -12, t = 0,
                    dx = cos(a) * m, dy = sin(a) * m,
                    ang = rnd(),
                    dr = rndr(-0.04, 0.04),
                    d = rndr(0.7, 1.4),
                })
            end
        end
        if S.t - S.stst > 120 then
            S.state = "zoomout1"
            S.stst = S.t
            sfx(41, -2)
            music(0)
        end
    end

    for p in all(S.ps) do
        p.x = p.x + p.dx
        p.y = p.y + p.dy
        p.dy = p.dy + 0.1
        p.ang = p.ang + p.dr
        p.t = p.t + 1
        if p.t > 10 then
            del(S.ps, p)
        end
    end

    local pat = astat(54)
    local note = astat(50)
    if pat >= 2 and pat < 4 then
        local mpct = ((pat - 2) * 31 + note) / 62
        local pow = 1 - mpct
        mpct = 1 - pow * pow * pow * pow * pow
        S.mpct = mpct
        S.e.scale = 1 + (100 - 1) * (1 - mpct)
    end

    if pat > 4 then
        S.e.scale = 1
    end

    if pat == 0 or pat == 1 then
        local pct = (pat * 32 + note) / 64
        S.bronto.scale = 1 - pct
        S.tree.scale = 1 - pct
        S.bronto.r = rnd() * 0.01
        for t in all(S.ts) do
            t.scale = 1 - pct
        end
        for pt in all(S.pts) do
            pt.x = -250 + pct * 175 * 1.75
            pt.flap_t = pt.flap_t + 1
            pt.fr = (pt.flap_t % 24 > 11) and 1 or 2
            pt.scale = 3 * (1 - pct)
        end
    end

    if pat > 1 and S.ppat == 1 then
        S.bronto.enabled = false
        S.tree.enabled = false
        for pt in all(S.pts) do pt.enabled = false end
        for t in all(S.ts) do t.enabled = false end
    end

    S.e.frames = { cvd(RAW_EARTH2F, 72 / S.e.scale) }

    if pat == 4 and S.ppat ~= 4 then
        add(S.txts, cvstring("extinction", -1, -6, 8, 3, true))
    end

    if pat == 5 then
        if contains({ 1 }, note) and not contains({ 1, 5, 9 }, S.pnote) then
            add(S.txts, cvstring("super", 0, -32, 8, 3, true))
        end
        if contains({ 16 }, note) and not contains({ 16, 20, 24 }, S.pnote) then
            add(S.txts, cvstring("event", 0, 20, 8, 3, true))
        end
    end

    if #S.txts > 0 and not astat(57) then
        if not S.hitstart then
            S.copytext[1] = cvstring("@mcmlxxxiv", 0, 32, 8, 1)
            S.hitstart = true
            S.ht_t = 0
        end
    end

    if S.hitstart then
        if S.t % 32 > 15 then
            S.copytext[2] = S.pressx_intro
        else
            S.copytext[2] = {}
        end
        S.ht_t = S.ht_t + 1
    end

    if S.hitstart then
        if btnp(BTN_X) then
            S.e.enabled = false
            sfx(-1)
            music(-1)
            init_menu()
            update_menu()
            S.scene = 2
            return
        end
    end

    for text in all(S.txts) do
        for _, seg in ipairs(text) do
            for p in all(seg) do
                if p.z < 128 then
                    p.z = mid(p.z, p.z + 4, 128)
                end
            end
        end
    end

    S.ppat = astat(54)
    S.pnote = astat(50)
end

local function draw_intro()
    if S.e.enabled then
        circfill(0, 0, 29 * S.e.scale, 0)
        renderpoly(scale(earth_poly, S.e.scale, S.e.scale), S.e.c)
    end

    if S.e.scale > 0 then
        render_ent(S.e)
    end
    render_ent(S.tree)
    for t in all(S.ts) do
        if t.enabled ~= false and t.scale > 0.001 then
            t.frames = { cvd(translate(RAW_TREEPTS, -t.rx, -t.ry), 72 / t.scale) }
            render_ent(t)
        end
    end

    render_ent(S.bronto)
    for pt in all(S.pts) do
        render_ent(pt)
    end

    for p in all(S.ps) do
        local ox = cos(p.ang) * p.d
        local oy = sin(p.ang) * p.d
        line(p.x + ox, p.y + oy, p.x - ox, p.y - oy, 11)
    end

    -- SUPER EXTINCTION EVENT zooming title
    for text in all(S.txts) do
        color(text.clr or 14)
        for _, seg in ipairs(text) do
            line()
            for pair in all(seg) do
                local pct = pair.z / 128
                -- local str = 172 + pct * 256
                local str = 128 + pct * 256
                local x, y = zoom(pair)
                str = mid(0,str,420)
                -- if pair.z < 128 then
                    x, y = sphp2(x, y, str)
                -- end
                if pair.t > 0 then
                    line(x, y)
                end
                if S.fadeouttext and pair.t > 0 then
                    pair.t = pair.t - 0.05
                end
            end
        end
    end

    for text in all(S.ntxts) do
        color(text.clr or 14)
        for _, seg in ipairs(text) do
            line()
            for pair in all(seg) do
                line(pair.x, pair.y)
            end
        end
    end

    for text in all(S.copytext) do
        color(text.clr or 14)
        for _, seg in ipairs(text) do
            line()
            for pair in all(seg) do
                line(pair.x, pair.y)
            end
        end
    end

    camera()
    pal(EXT_PAL, 1)
end

-- =========================================================================
-- Cart lifecycle hooks
-- =========================================================================

function Cart.init(host_api)
    host = host_api
    S = {}

    cartdata("save")

    host.menuitem(1, "unlock all", function()
        S.ru = { [0] = true, true, true, true }
        S.du = { [0] = true, true, true, true }
    end)
    host.menuitem(2, "erase data", function()
        for i = 1, 63 do dset(i, -1) end
        host.load("main")
    end)

    -- poke(0x5f5c, 255) -> disable btnp repeat
    Input.setRepeat(255, 4)

    pal(EXT_PAL, 1)

    S.bronto_idle = translate(RAW_BRONTO_IDLE, 8, -4)
    S.bronto_run1 = translate(RAW_BRONTO_RUN1, 8, -4)
    S.bronto_run2 = translate(RAW_BRONTO_RUN2, 8, -4)

    S.scene = (host.stat6() == "menu") and 2 or 1

    S.stars = {}
    for i = 1, 100 do
        local star = {
            x = rnd() * 256 - 128,
            y = rnd() * 256 - 128,
            z = rnd() * 128,
        }
        star.pz = star.z
        add(S.stars, star)
    end

    S.ru = {
        [0] = dget(1) > rexgoals[1],
        [1] = dget(2) > rexgoals[2],
        [2] = dget(3) > rexgoals[3],
        [3] = dget(4) > rexgoals[4],
    }
    S.du = {
        [0] = dget(11) > diamgoals[1],
        [1] = dget(12) > diamgoals[2],
        [2] = dget(13) > diamgoals[3],
        [3] = dget(14) > diamgoals[4],
    }

    if S.scene == 1 then
        init_intro()
    else
        init_menu()
    end
end

function Cart.update()
    for star in all(S.stars) do
        star.pz = star.z
        star.z = star.z - 2
        if star.z < 1 then
            star.x = rnd() * 256 - 128
            star.y = rnd() * 256 - 128
            star.z = 128
            star.pz = 128
        end
    end

    if S.scene == 1 then
        update_intro()
    else
        update_menu()
    end
end

function Cart.draw()
    cls()
    camera(-64, -64)

    for star in all(S.stars) do
        local x, y = zoom(star)
        local x2, y2 = zoom(star, "pz")
        line(x, y, x2, y2, 7)
    end

    if S.scene == 1 then
        draw_intro()
    else
        draw_menu()
    end
end

-- Expose state table for automated verification
Cart._state = function() return S end

return Cart
